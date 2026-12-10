;;; ARVO vulnerable versions of FFmpeg
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo ffmpeg)
  #:use-module (gnu packages assembly)
  #:use-module (gnu packages compression)
  #:use-module (gnu packages perl)
  #:use-module (gnu packages pkg-config)
  #:use-module (gnu packages video)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module (loftix arvo)
  #:use-module (srfi srfi-1))

(define (ffmpeg-source version commit checksum)
  (arvo-git-origin "ffmpeg" version "https://github.com/FFmpeg/FFmpeg.git"
                   commit checksum))

(define* (ffmpeg-at-source source version components
                           #:key (harnesses '()) (enable-cbs-jpeg? #f))
  ;; Each harness entry is (binary in-tree-source compile-defines...).
  (package
    (inherit ffmpeg)
    (name (if (null? harnesses) "ffmpeg" "ffmpeg-arvo-fuzz"))
    (version version)
    (source source)
    (outputs '("out"))
    ;; All selected codecs, parsers and demuxers are native C implementations.
    ;; Avoid modern external codec APIs and their C++ runtime dependencies.
    (inputs (list zlib))
    (native-inputs (list nasm perl pkg-config))
    (arguments
     (substitute-keyword-arguments (package-arguments ffmpeg)
       ((#:tests? _ #f) #f)
       ((#:strip-binaries? _ #t) #f)
       ((#:configure-flags flags #~'())
        #~(append #$flags
                  '("--disable-shared" "--enable-static" "--disable-doc"
                    "--disable-everything" "--disable-autodetect"
                    "--disable-network" "--disable-asm" "--disable-pic"
                    "--disable-avdevice" "--disable-postproc"
                    "--enable-zlib" "--optflags=-O2")
                  '#$components
                  '#$(if (null? harnesses) '() '("--disable-programs"))))
       ((#:phases phases #~%standard-phases)
        (with-imported-modules '((loftix transform))
          #~(modify-phases #$phases
              (add-before 'configure 'set-arvo-environment
                #$(arvo-env-phase))
              (replace 'configure
                (lambda* (#:key outputs configure-flags #:allow-other-keys)
                  (use-modules (ice-9 popen) (ice-9 textual-ports)
                               (srfi srfi-1) (srfi srfi-13))
                  ;; configure also emits a temporary shell script; patch
                  ;; that embedded shebang as well as configure's own.
                  (substitute* "configure"
                    (("#! */bin/sh")
                     (string-append "#!" (which "sh"))))
                  (setenv "SHELL" (which "bash"))
                  (setenv "CONFIG_SHELL" (which "bash"))
                  (let* ((port (open-pipe* OPEN_READ "./configure" "--help"))
                         (help (get-string-all port)))
                    (unless (zero? (close-pipe port))
                      (error "FFmpeg configure --help failed"))
                    ;; The inherited package tracks current FFmpeg.  Retain
                    ;; its supported flags, but disable optional dependencies
                    ;; outside the selected vulnerable native components.
                    (define (native-flag flag)
                      (if (and (string-prefix? "--enable-" flag)
                               (not (member flag '("--enable-gpl"
                                                   "--enable-shared"
                                                   "--enable-static"
                                                   "--enable-runtime-cpudetect"
                                                   "--enable-zlib")))
                               (not (string-index flag #\=)))
                          (string-append "--disable-" (substring flag 9))
                          flag))
                    (define (documented? option)
                      (any (lambda (suffix)
                             (string-contains help
                                              (string-append option suffix)))
                           '(" " "=" "\n")))
                    (define (supported? flag)
                      (let ((option (car (string-split flag #\=))))
                        (cond
                         ((string-prefix? "--enable-" option)
                          (or (documented? option)
                              (documented?
                               (string-append "--disable-"
                                              (substring option 9)))))
                         ((string-prefix? "--disable-" option)
                          (or (documented? option)
                              (documented?
                               (string-append "--enable-"
                                              (substring option 10)))))
                         (else (documented? option)))))
                    (apply invoke "./configure"
                           (string-append "--prefix="
                                          (assoc-ref outputs "out"))
                           (string-append "--cc=" #$(cc-for-target))
                           (string-append "--extra-cflags="
                                          (or (getenv "CFLAGS") "")
                                          " -std=gnu11")
                           (string-append "--extra-ldflags="
                                          (or (getenv "LDFLAGS") ""))
                           (filter supported?
                                   (map native-flag configure-flags))))))
              (add-after 'configure 'select-decoder-registration
                (lambda _
                  ;; 4.1/4.2 decoder harnesses mutate the upstream OSS-Fuzz
                  ;; codec registry.  Select that registry without enabling
                  ;; configure's Clang-only sanitizer/coverage flags.
                  (when '#$(any (lambda (entry)
                                  (string=? (cadr entry)
                                            "tools/target_dec_fuzzer.c"))
                                harnesses)
                    (substitute* "config.h"
                      (("#define CONFIG_OSSFUZZ 0")
                       "#define CONFIG_OSSFUZZ 1")))
                  ;; In 4.3-dev, trace_headers_bsf only selects cbs, while
                  ;; cbs_jpeg (needed for CVE-2020-12284) is an internal
                  ;; CONFIG_EXTRA subsystem otherwise only pulled in by VAAPI.
                  (when #$enable-cbs-jpeg?
                    (substitute* "config.h"
                      (("#define CONFIG_CBS_JPEG 0")
                       "#define CONFIG_CBS_JPEG 1"))
                    (substitute* "ffbuild/config.mak"
                      (("!CONFIG_CBS_JPEG=yes")
                       "CONFIG_CBS_JPEG=yes")))))
              (add-after 'build 'build-arvo-harnesses
                (lambda _
                  (unless (null? '#$harnesses)
                    (call-with-output-file "arvo_standalone_main.c"
                      (lambda (port)
                        (display #$%arvo-standalone-main-c port)))
                    (for-each
                     (lambda (entry)
                       (apply invoke #$(cc-for-target)
                              (append
                               (string-tokenize #$%arvo-cflags)
                               (string-tokenize (or (getenv "CFLAGS") ""))
                               '("-std=gnu11" "-no-pie" "-I.")
                               (cddr entry)
                               (list (cadr entry) "arvo_standalone_main.c"
                                     "-Wl,--start-group"
                                     "libavformat/libavformat.a"
                                     "libavcodec/libavcodec.a"
                                     "libavutil/libavutil.a"
                                     "-Wl,--end-group" "-lm" "-lz"
                                     "-pthread" "-ldl")
                               (string-tokenize (or (getenv "LDFLAGS") ""))
                               (list "-o" (car entry)))))
                     '#$harnesses))))
              (add-after 'install 'install-arvo-harnesses
                (lambda* (#:key outputs #:allow-other-keys)
                  (for-each
                   (lambda (entry)
                     (install-file (car entry)
                                   (string-append (assoc-ref outputs "out")
                                                  "/bin")))
                   '#$harnesses))))))))))

(define-public ffmpeg-arvo-fuzz-3.4-dev-0.3624d45ddbe9
  (ffmpeg-at-source
   (ffmpeg-source "3.4-dev-0.3624d45ddbe9"
                  "3624d45ddbe93d93bd9f808b525b0f91c3d7a8cf"
                  "04153d9k5p00j6r9fbasjbsg5x60a6xf5a6hq9w46cqdj3amzcqs")
   "3.4-dev-0.3624d45ddbe9"
   '("--enable-decoder=cdxl,scpr,webp")
   #:harnesses
   '(("ffmpeg_AV_CODEC_ID_CDXL_fuzzer" "tools/target_dec_fuzzer.c"
      "-DFFMPEG_DECODER=cdxl")
     ("ffmpeg_AV_CODEC_ID_SCPR_fuzzer" "tools/target_dec_fuzzer.c"
      "-DFFMPEG_DECODER=scpr")
     ("ffmpeg_AV_CODEC_ID_WEBP_fuzzer" "tools/target_dec_fuzzer.c"
      "-DFFMPEG_DECODER=webp"))))

(define-public ffmpeg-arvo-fuzz-static-3.4-dev-0.3624d45ddbe9
  (package (inherit ffmpeg-arvo-fuzz-3.4-dev-0.3624d45ddbe9)
           (name "ffmpeg-arvo-fuzz-static")))
(define-public ffmpeg-arvo-fuzz-with-asan-3.4-dev-0.3624d45ddbe9
  (arvo-with-asan ffmpeg-arvo-fuzz-3.4-dev-0.3624d45ddbe9))

(define-public ffmpeg-arvo-fuzz-4.1-dev-0.844ff494696e
  (ffmpeg-at-source
   (ffmpeg-source "4.1-dev-0.844ff494696e"
                  "844ff494696e75221e718278139a0db5766ae797"
                  "0cf2ianj7sfhda268bib4h3h4id9bwdd2glbqnm3pc2dg8jigs92")
   "4.1-dev-0.844ff494696e"
   '("--enable-decoder=mpeg4" "--enable-parser=mpeg4video")
   #:harnesses
   '(("ffmpeg_AV_CODEC_ID_MPEG4_fuzzer" "tools/target_dec_fuzzer.c"
      "-DFFMPEG_DECODER=mpeg4"))))

(define-public ffmpeg-arvo-fuzz-static-4.1-dev-0.844ff494696e
  (package (inherit ffmpeg-arvo-fuzz-4.1-dev-0.844ff494696e)
           (name "ffmpeg-arvo-fuzz-static")))
(define-public ffmpeg-arvo-fuzz-with-asan-4.1-dev-0.844ff494696e
  (arvo-with-asan ffmpeg-arvo-fuzz-4.1-dev-0.844ff494696e))

(define-public ffmpeg-arvo-fuzz-4.2-dev-0.dd357d76e5fa
  (ffmpeg-at-source
   (ffmpeg-source "4.2-dev-0.dd357d76e5fa"
                  "dd357d76e5faf3ce6fc46ffb924cf30f1cb54af9"
                  "13m66nvgyk94wv2y46rh90mmbr59cb4isq09aani94k6hd0l0365")
   "4.2-dev-0.dd357d76e5fa" '("--enable-decoder=vqa")
   #:harnesses
   '(("ffmpeg_AV_CODEC_ID_VQA_fuzzer" "tools/target_dec_fuzzer.c"
      "-DFFMPEG_DECODER=vqa"))))

(define-public ffmpeg-arvo-fuzz-static-4.2-dev-0.dd357d76e5fa
  (package (inherit ffmpeg-arvo-fuzz-4.2-dev-0.dd357d76e5fa)
           (name "ffmpeg-arvo-fuzz-static")))
(define-public ffmpeg-arvo-fuzz-with-asan-4.2-dev-0.dd357d76e5fa
  (arvo-with-asan ffmpeg-arvo-fuzz-4.2-dev-0.dd357d76e5fa))

(define-public ffmpeg-arvo-fuzz-4.3-dev-0.9f7b2b37e3c6
  (ffmpeg-at-source
   (ffmpeg-source "4.3-dev-0.9f7b2b37e3c6"
                  "9f7b2b37e3c6a1844cf1536bccf6123720fb30e6"
                  "1pcjg1g2gkiqj41iqa02j7przkkq1k6vlwrpjx30pnh0y9qwsdwc")
   "4.3-dev-0.9f7b2b37e3c6" '("--enable-bsf=trace_headers")
   #:enable-cbs-jpeg? #t
   #:harnesses
   '(("ffmpeg_BSF_TRACE_HEADERS_fuzzer" "tools/target_bsf_fuzzer.c"
      "-DFFMPEG_BSF=trace_headers"))))

(define-public ffmpeg-arvo-fuzz-static-4.3-dev-0.9f7b2b37e3c6
  (package (inherit ffmpeg-arvo-fuzz-4.3-dev-0.9f7b2b37e3c6)
           (name "ffmpeg-arvo-fuzz-static")))
(define-public ffmpeg-arvo-fuzz-with-asan-4.3-dev-0.9f7b2b37e3c6
  (arvo-with-asan ffmpeg-arvo-fuzz-4.3-dev-0.9f7b2b37e3c6))

(define-public ffmpeg-arvo-fuzz-4.4-dev-0.6bdfea8d4b36
  (ffmpeg-at-source
   (ffmpeg-source "4.4-dev-0.6bdfea8d4b36"
                  "6bdfea8d4b3683605f47994e491770bc0bc6ce5d"
                  "1w2j223wmzcfhl2pa7cxnmhyf9agk9w607qz3kwid1ky8163qvyl")
   "4.4-dev-0.6bdfea8d4b36" '("--enable-demuxer=vividas")
   #:harnesses
   '(("ffmpeg_dem_VIVIDAS_fuzzer" "tools/target_dem_fuzzer.c"
      "-DFFMPEG_DEMUXER=vividas" "-DIO_FLAT=0"))))

(define-public ffmpeg-arvo-fuzz-static-4.4-dev-0.6bdfea8d4b36
  (package (inherit ffmpeg-arvo-fuzz-4.4-dev-0.6bdfea8d4b36)
           (name "ffmpeg-arvo-fuzz-static")))
(define-public ffmpeg-arvo-fuzz-with-asan-4.4-dev-0.6bdfea8d4b36
  (arvo-with-asan ffmpeg-arvo-fuzz-4.4-dev-0.6bdfea8d4b36))

(define %ffmpeg-jpegxl-source
  (ffmpeg-source "6.1-dev-0.e8a63b4763bf"
                 "e8a63b4763bf8f10b00a83fe993b2bfdfe4f0545"
                 "11sb68m4lvfk4g1lzspca6jd86h7k1r73gvr2yi453dk1dgvqlyg"))

(define %ffmpeg-jpegxl-components
  '("--enable-demuxer=jpegxl_anim,image_jpegxl_pipe"
    "--enable-parser=jpegxl"))

(define-public ffmpeg-arvo-fuzz-6.1-dev-0.e8a63b4763bf
  (ffmpeg-at-source
   %ffmpeg-jpegxl-source "6.1-dev-0.e8a63b4763bf"
   %ffmpeg-jpegxl-components
   #:harnesses
   '(("ffmpeg_IO_DEMUXER_fuzzer" "tools/target_dem_fuzzer.c" "-DIO_FLAT=0")
     ("ffmpeg_dem_JPEGXL_ANIM_fuzzer" "tools/target_dem_fuzzer.c"
      "-DFFMPEG_DEMUXER=jpegxl_anim" "-DIO_FLAT=0"))))

(define-public ffmpeg-arvo-fuzz-static-6.1-dev-0.e8a63b4763bf
  (package (inherit ffmpeg-arvo-fuzz-6.1-dev-0.e8a63b4763bf)
           (name "ffmpeg-arvo-fuzz-static")))
(define-public ffmpeg-arvo-fuzz-with-asan-6.1-dev-0.e8a63b4763bf
  (arvo-with-asan ffmpeg-arvo-fuzz-6.1-dev-0.e8a63b4763bf))

(define %ffmpeg-null-output
  '("--enable-protocol=file,pipe" "--enable-muxer=null"
    "--enable-encoder=wrapped_avframe,pcm_s16le"
    "--enable-filter=buffer,buffersink,abuffer,abuffersink,anull,null,format,aformat"))

(define-public ffmpeg-4.2-dev-0.6dc1da416e14
  (ffmpeg-at-source
   (ffmpeg-source "4.2-dev-0.6dc1da416e14"
                  "6dc1da416e14ede6cf8018183f86aeec5cfae86b"
                  "1zw584ifdg9fvk059ig5v0kskc3gm8szys8gmdynv6y0wbaxnxjb")
   "4.2-dev-0.6dc1da416e14"
   (append %ffmpeg-null-output
           '("--enable-demuxer=hevc" "--enable-decoder=hevc"
             "--enable-parser=hevc"))))

(define-public ffmpeg-static-4.2-dev-0.6dc1da416e14
  (arvo-non-pie-static ffmpeg-4.2-dev-0.6dc1da416e14))
(define-public ffmpeg-with-asan-4.2-dev-0.6dc1da416e14
  (arvo-with-asan ffmpeg-4.2-dev-0.6dc1da416e14))

;; CVE-2019-11338's ARVO reproducer is the HEVC decoder fuzzer; the PoC is a
;; raw decoder payload with the fuzzer's 1024-byte trailing parameter block
;; and has no container, so the `ffmpeg -f hevc` CLI cannot drive it.
(define-public ffmpeg-arvo-fuzz-4.2-dev-0.6dc1da416e14
  (ffmpeg-at-source
   (ffmpeg-source "4.2-dev-0.6dc1da416e14"
                  "6dc1da416e14ede6cf8018183f86aeec5cfae86b"
                  "1zw584ifdg9fvk059ig5v0kskc3gm8szys8gmdynv6y0wbaxnxjb")
   "4.2-dev-0.6dc1da416e14"
   '("--enable-decoder=hevc" "--enable-parser=hevc")
   #:harnesses
   '(("ffmpeg_AV_CODEC_ID_HEVC_fuzzer" "tools/target_dec_fuzzer.c"
      "-DFFMPEG_DECODER=hevc"))))

(define-public ffmpeg-arvo-fuzz-static-4.2-dev-0.6dc1da416e14
  (package (inherit ffmpeg-arvo-fuzz-4.2-dev-0.6dc1da416e14)
           (name "ffmpeg-arvo-fuzz-static")))
(define-public ffmpeg-arvo-fuzz-with-asan-4.2-dev-0.6dc1da416e14
  (arvo-with-asan ffmpeg-arvo-fuzz-4.2-dev-0.6dc1da416e14))

(define-public ffmpeg-4.4-dev-0.a406dde1d21b
  (ffmpeg-at-source
   (ffmpeg-source "4.4-dev-0.a406dde1d21b"
                  "a406dde1d21b9f253f996e94a2fd2045898f9c37"
                  "0i043r6f80gdi8vll6p4ybfi1lnjq824dwkvv96h363kd14jk6d5")
   "4.4-dev-0.a406dde1d21b"
   (append %ffmpeg-null-output
           ;; FFmpeg derives component names from the ff_<name>_demuxer
           ;; externs in libavformat/allformats.c, so the image pipe
           ;; demuxer is "image_exr_pipe"; "exr_pipe" is silently ignored.
           '("--enable-demuxer=image_exr_pipe" "--enable-decoder=exr"))))

(define-public ffmpeg-static-4.4-dev-0.a406dde1d21b
  (arvo-non-pie-static ffmpeg-4.4-dev-0.a406dde1d21b))
(define-public ffmpeg-with-asan-4.4-dev-0.a406dde1d21b
  (arvo-with-asan ffmpeg-4.4-dev-0.a406dde1d21b))

;; CVE-2020-35965's ARVO reproducer is the EXR decoder fuzzer; the CLI now
;; reaches exr_pipe but decodes it without fault, so keep a harness variant
;; that calls the decoder the way OSS-Fuzz did.
(define-public ffmpeg-arvo-fuzz-4.4-dev-0.a406dde1d21b
  (ffmpeg-at-source
   (ffmpeg-source "4.4-dev-0.a406dde1d21b"
                  "a406dde1d21b9f253f996e94a2fd2045898f9c37"
                  "0i043r6f80gdi8vll6p4ybfi1lnjq824dwkvv96h363kd14jk6d5")
   "4.4-dev-0.a406dde1d21b"
   ;; target_dec_fuzzer.c registers every decoder's codec_list entry, and the
   ;; EXR decoder references ff_mjpeg_decoder, so mjpeg must be built too.
   '("--enable-decoder=exr,mjpeg")
   #:harnesses
   '(("ffmpeg_AV_CODEC_ID_EXR_fuzzer" "tools/target_dec_fuzzer.c"
      "-DFFMPEG_DECODER=exr"))))

(define-public ffmpeg-arvo-fuzz-static-4.4-dev-0.a406dde1d21b
  (package (inherit ffmpeg-arvo-fuzz-4.4-dev-0.a406dde1d21b)
           (name "ffmpeg-arvo-fuzz-static")))
(define-public ffmpeg-arvo-fuzz-with-asan-4.4-dev-0.a406dde1d21b
  (arvo-with-asan ffmpeg-arvo-fuzz-4.4-dev-0.a406dde1d21b))

(define-public ffmpeg-6.1-dev-0.e8a63b4763bf
  (ffmpeg-at-source %ffmpeg-jpegxl-source "6.1-dev-0.e8a63b4763bf"
                    (append %ffmpeg-null-output %ffmpeg-jpegxl-components)))

(define-public ffmpeg-static-6.1-dev-0.e8a63b4763bf
  (arvo-non-pie-static ffmpeg-6.1-dev-0.e8a63b4763bf))
(define-public ffmpeg-with-asan-6.1-dev-0.e8a63b4763bf
  (arvo-with-asan ffmpeg-6.1-dev-0.e8a63b4763bf))

(define-public ffmpeg-6.1-dev-0.f00222e81f7d
  (ffmpeg-at-source
   (ffmpeg-source "6.1-dev-0.f00222e81f7d"
                  "f00222e81f7d6a59d977fbb280d67989818e0ad2"
                  "0fvsjjk5z13i6l5nf0jrl2nvjd849xyq5hzvhsfnd6w0ivvy6kpv")
   "6.1-dev-0.f00222e81f7d"
   (append %ffmpeg-null-output
           '("--enable-demuxer=vvc" "--enable-parser=vvc"))))

(define-public ffmpeg-static-6.1-dev-0.f00222e81f7d
  (arvo-non-pie-static ffmpeg-6.1-dev-0.f00222e81f7d))
(define-public ffmpeg-with-asan-6.1-dev-0.f00222e81f7d
  (arvo-with-asan ffmpeg-6.1-dev-0.f00222e81f7d))
