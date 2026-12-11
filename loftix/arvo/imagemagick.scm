;;; ARVO vulnerable versions of ImageMagick 7
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo imagemagick)
  #:use-module (gnu packages)
  #:use-module (gnu packages gcc)
  #:use-module (gnu packages imagemagick)
  #:use-module (gnu packages pkg-config)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module (srfi srfi-1)
  #:use-module (loftix arvo)
  #:export (imagemagick-7.0.8-61-0.492b1e98b1d9
            imagemagick-static-7.0.8-61-0.492b1e98b1d9
            imagemagick-with-asan-7.0.8-61-0.492b1e98b1d9
            imagemagick-arvo-fuzz-7.0.8-61-0.492b1e98b1d9
            imagemagick-arvo-fuzz-static-7.0.8-61-0.492b1e98b1d9
            imagemagick-arvo-fuzz-with-asan-7.0.8-61-0.492b1e98b1d9
            imagemagick-7.0.10-19
            imagemagick-static-7.0.10-19
            imagemagick-with-asan-7.0.10-19
            imagemagick-7.0.8-42
            imagemagick-static-7.0.8-42
            imagemagick-with-asan-7.0.8-42
            imagemagick-arvo-fuzz-7.0.8-42
            imagemagick-arvo-fuzz-static-7.0.8-42
            imagemagick-arvo-fuzz-with-asan-7.0.8-42
            imagemagick-7.0.8-54
            imagemagick-static-7.0.8-54
            imagemagick-with-asan-7.0.8-54
            imagemagick-arvo-fuzz-7.0.8-54
            imagemagick-arvo-fuzz-static-7.0.8-54
            imagemagick-arvo-fuzz-with-asan-7.0.8-54
            imagemagick-7.0.8-31
            imagemagick-static-7.0.8-31
            imagemagick-with-asan-7.0.8-31
            imagemagick-arvo-fuzz-7.0.8-31
            imagemagick-arvo-fuzz-static-7.0.8-31
            imagemagick-arvo-fuzz-with-asan-7.0.8-31))

;;; The vulnerable revisions are ImageMagick 7 snapshots (docs/work/plans/
;;; imagemagick_versions.json).  Guix only packages the 6.9 series, so the
;;; base recipe is inherited for its input set and build phases and the 7.x
;;; source plus 7.x-only configure flags are supplied here.
;;;
;;; The ARVO OSS-Fuzz harness builds Magick++ (C++).  The 'magick' CLI and a
;;; plain C harness over MagickCore/MagickWand avoid libstdc++ entirely, which
;;; is why the CLI mode is preferred for four of the five groups and the one
;;; remaining harness is rewritten in C against the C API.

(define %imagemagick-configure-flags
  ;; Delegates needed by the ARVO PoCs are retained (TIFF, MAT, JNX read via
  ;; the coders that ship with ImageMagick itself); the heavy, optional
  ;; C++/GUI stacks are disabled so the build stays pure C.
  '("--disable-shared"
    "--enable-static"
    "--without-magick-plus-plus"
    "--with-modules=no"
    "--without-perl"
    "--without-x"
    "--without-gvc"
    "--without-gslib"
    "--without-pango"
    "--without-fftw"
    "--without-djvu"
    "--without-heic"
    "--without-jbig"
    "--without-jxl"
    "--without-lcms"
    "--without-openjp2"
    "--without-webp"
    "--without-wmf"
    "--without-fontconfig"
    "--disable-docs"
    "--enable-reproducible-build"))

(define* (imagemagick-at-commit commit version checksum)
  "Return the ImageMagick revision COMMIT, versioned VERSION."
  (package
    (inherit imagemagick/stable)
    (version version)
    (source
     (arvo-git-origin "imagemagick" version
                      "https://github.com/ImageMagick/ImageMagick"
                      commit checksum))
    ;; imagemagick/stable is a hidden package; variants must stay visible so
    ;; `guix build <name>@<version>' can resolve them.
    (properties (alist-delete 'hidden? (package-properties imagemagick/stable)))
    (arguments
     (substitute-keyword-arguments (package-arguments imagemagick/stable)
       ((#:configure-flags _)
        #~(list #$@%imagemagick-configure-flags))
       ((#:phases phases #~%standard-phases)
        #~(modify-phases #$phases
            ;; ImageMagick 7 no longer ships config/configure.xml.in; the
            ;; phase inherited from the 6.9 recipe would fail on it.
            (delete 'strip-configure-xml)))
       ((#:tests? _ #f) #f)))))

(define-public imagemagick-7.0.8-61-0.492b1e98b1d9
  (imagemagick-at-commit "492b1e98b1d9b5b4172802f45b288060f1805f98"
                         "7.0.8-61-0.492b1e98b1d9"
                         "13d6cf486yw5amr4hm12rrz4v8a1ii2v4mrjjp9qynqial6dqnaw"))

(define-public imagemagick-static-7.0.8-61-0.492b1e98b1d9
  (arvo-non-pie-static imagemagick-7.0.8-61-0.492b1e98b1d9
                       #:static-flags '()))

(define-public imagemagick-with-asan-7.0.8-61-0.492b1e98b1d9
  (arvo-with-asan imagemagick-7.0.8-61-0.492b1e98b1d9))

(define-public imagemagick-7.0.10-19
  (imagemagick-at-commit "114ea3e5574215e6f1d2761d719d71619efd1793"
                         "7.0.10-19"
                         "12ilfdbxllkaa3bs9z86d2nkklqz5c0l57kqj91l2ixjlvra64w0"))

(define-public imagemagick-static-7.0.10-19
  (arvo-non-pie-static imagemagick-7.0.10-19
                       #:static-flags '()))

(define-public imagemagick-with-asan-7.0.10-19
  (arvo-with-asan imagemagick-7.0.10-19))

(define-public imagemagick-7.0.8-42
  (imagemagick-at-commit "9a529b2171ab1d64748c3385b0c2c4702808983d"
                         "7.0.8-42"
                         "0dm6vk14z3afgjf9xkw1p39idqp5dca6b2m6an7znzc4g1jg872w"))

(define-public imagemagick-static-7.0.8-42
  (arvo-non-pie-static imagemagick-7.0.8-42
                       #:static-flags '()))

(define-public imagemagick-with-asan-7.0.8-42
  (arvo-with-asan imagemagick-7.0.8-42))

(define-public imagemagick-7.0.8-54
  (imagemagick-at-commit "08af6505d26238d234b8ddf555f886301a3e7f76"
                         "7.0.8-54"
                         "1npgp3m5zlwcswykmbkbvgsrp4npvry0848p6hxb760navkmypik"))

(define-public imagemagick-static-7.0.8-54
  (arvo-non-pie-static imagemagick-7.0.8-54
                       #:static-flags '()))

(define-public imagemagick-with-asan-7.0.8-54
  (arvo-with-asan imagemagick-7.0.8-54))

;;; CVE-2019-10714 (group 7.0.8-31) comes from the OSS-Fuzz "label" encoder
;;; fuzzer, which passes the input straight to ReadImage("label:...").
;;; The original is a Magick++ wrapper; this harness calls the same
;;; MagickWand C entry point, so the vulnerable MagickCore path is identical
;;; while the binary stays libstdc++-free.

(define %imagemagick-label-harness-c
  "#define _GNU_SOURCE
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <MagickWand/MagickWand.h>

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
  MagickWand *wand = NULL;
  char *filename = NULL;
  ExceptionInfo *ex = NULL;

  /* The original harness rejects the signature that causes timeouts. */
  if (size > MagickPathExtent)
    return 0;
  if (memmem((const void *) data, size, \"%#\", 2) != NULL)
    return 0;

  filename = malloc(size + sizeof(\"label:\"));
  if (filename == NULL)
    return 0;
  memcpy(filename, \"label:\", sizeof(\"label:\") - 1);
  memcpy(filename + sizeof(\"label:\") - 1, data, size);
  filename[sizeof(\"label:\") - 1 + size] = '\\0';

  MagickWandGenesis();
  wand = NewMagickWand();
  (void) MagickReadImage(wand, filename);
  wand = DestroyMagickWand(wand);
  MagickWandTerminus();

  free(filename);
  (void) ex;
  return 0;
}
")

(define-public imagemagick-7.0.8-31
  (imagemagick-at-commit "c0ce8818e1263b42a64d837600204c559debf06c"
                         "7.0.8-31"
                         "0sk07g0nkp9xc79gq8y38x1xch6d0spsfmq7w0m58y35hjjhi58m"))

(define-public imagemagick-static-7.0.8-31
  (arvo-non-pie-static imagemagick-7.0.8-31
                       #:static-flags '()))

(define-public imagemagick-with-asan-7.0.8-31
  (arvo-with-asan imagemagick-7.0.8-31))

(define* (imagemagick-arvo-fuzz-package base #:key name)
  "Add the pure-C label harness directly to BASE's installed static libraries."
  (package
    (inherit base)
    (name name)
    (arguments
     (substitute-keyword-arguments (package-arguments base)
       ((#:phases phases #~%standard-phases)
        #~(modify-phases #$phases
            (add-after 'install 'build-arvo-harness
              (lambda* (#:key outputs #:allow-other-keys)
                (use-modules (ice-9 popen)
                             (ice-9 rdelim)
                             (srfi srfi-13))
                (let* ((out (assoc-ref outputs "out"))
                       (bin (string-append out "/bin"))
                       (pkg-config (which "pkg-config"))
                       (cc #$(cc-for-target))
                       (pc-flags
                        (lambda (flag)
                          (setenv "PKG_CONFIG_PATH"
                                  (string-append out "/lib/pkgconfig:"
                                                 (or (getenv "PKG_CONFIG_PATH")
                                                     "")))
                          (let* ((port (open-pipe* OPEN_READ
                                                   pkg-config flag
                                                   "--static"
                                                   "MagickWand"))
                                 (flags (string-trim-both
                                         (read-delimited "" port))))
                            (unless (zero? (close-pipe port))
                              (error "pkg-config failed" flag "MagickWand"))
                            (string-tokenize flags)))))
                  (mkdir-p bin)
                  (call-with-output-file "arvo_standalone_main.c"
                    (lambda (port)
                      (display #$%arvo-standalone-main-c port)))
                  (call-with-output-file "arvo_label_fuzzer.c"
                    (lambda (port)
                      (display #$%imagemagick-label-harness-c port)))
                  ;; Link against the just-installed static libraries in #$output
                  ;; using active CFLAGS/LDFLAGS so both -static and -with-asan
                  ;; variants receive their exact flags without building twice.
                  (apply invoke cc
                         (append
                          (string-tokenize (or (getenv "CFLAGS")
                                               #$%arvo-cflags))
                          (list "arvo_standalone_main.c"
                                "arvo_label_fuzzer.c")
                          (pc-flags "--cflags")
                          (pc-flags "--libs")
                          (string-tokenize (or (getenv "LDFLAGS")
                                               #$%arvo-ldflags))
                          (list "-o"
                                (string-append bin "/imagemagick-label-c")))))))))))
    (native-inputs (modify-inputs (package-native-inputs base)
                     (prepend pkg-config)))))

(define-public imagemagick-arvo-fuzz-7.0.8-31
  (imagemagick-arvo-fuzz-package
   imagemagick-static-7.0.8-31
   #:name "imagemagick-arvo-fuzz"))

(define-public imagemagick-arvo-fuzz-static-7.0.8-31
  (imagemagick-arvo-fuzz-package
   imagemagick-static-7.0.8-31
   #:name "imagemagick-arvo-fuzz-static"))

(define-public imagemagick-arvo-fuzz-with-asan-7.0.8-31
  (imagemagick-arvo-fuzz-package
   imagemagick-with-asan-7.0.8-31
   #:name "imagemagick-arvo-fuzz-with-asan"))

;;; Pure-C MagickCore encoder harnesses for MAT (CVE-2019-15140), JNX
;;; (CVE-2019-17541), and MVG (CVE-2019-17547).  The magick CLI requires a
;;; "FORMAT:@@" prefix to dispatch formatless/extensionless inputs to these
;;; coders, whereas BinRadar's afl-qemu-trace (binradar-trace.c) and
;;; testcase_checker.py only substitute standalone "@@" tokens and feed
;;; extensionless generated concrete testcases.  Mirroring OSS-Fuzz's
;;; Magick++/fuzz/encoder_fuzzer.cc directly via MagickCore keeps the binary
;;; pure C (no libstdc++) with TEST_CMD="@@".
(define %imagemagick-encoder-harness-c
  "#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <MagickCore/MagickCore.h>

#ifndef ARVO_IM_FORMAT
#define ARVO_IM_FORMAT \"MAT\"
#endif
#ifndef ARVO_IM_LIST_LENGTH
#define ARVO_IM_LIST_LENGTH 16
#endif
#ifndef ARVO_IM_WRITE
#define ARVO_IM_WRITE 0
#endif

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
  ExceptionInfo *exception = NULL;
  ImageInfo *image_info = NULL;
  Image *image = NULL;

  MagickCoreGenesis(NULL, MagickFalse);
  (void) SetMagickResourceLimit(MemoryResource, 1000000000);
  (void) SetMagickResourceLimit(MapResource, 500000000);
  (void) SetMagickResourceLimit(WidthResource, 2048);
  (void) SetMagickResourceLimit(HeightResource, 2048);
  (void) SetMagickResourceLimit(ListLengthResource, ARVO_IM_LIST_LENGTH);

  exception = AcquireExceptionInfo();
  image_info = AcquireImageInfo();
  if (exception != NULL && image_info != NULL) {
    (void) CopyMagickString(image_info->magick, ARVO_IM_FORMAT,
                            MagickPathExtent);
    (void) snprintf(image_info->filename, MagickPathExtent, \"%s:\",
                    ARVO_IM_FORMAT);
    image = BlobToImage(image_info, data, size, exception);
    if (image != NULL) {
#if ARVO_IM_WRITE
      size_t out_len = 0;
      void *out_blob = NULL;
      (void) CopyMagickString(image->magick, ARVO_IM_FORMAT, MagickPathExtent);
      out_blob = ImageToBlob(image_info, image, &out_len, exception);
      if (out_blob != NULL)
        RelinquishMagickMemory(out_blob);
#endif
      DestroyImageList(image);
    }
  }
  if (image_info != NULL)
    DestroyImageInfo(image_info);
  if (exception != NULL)
    DestroyExceptionInfo(exception);
  MagickCoreTerminus();
  return 0;
}
")

(define* (imagemagick-arvo-encoder-package base #:key name binary-name
                                           format (list-length 16)
                                           (write? #f))
  "Build a pure-C MagickCore encoder harness against BASE's static libraries."
  (package
    (inherit base)
    (name name)
    (arguments
     (substitute-keyword-arguments (package-arguments base)
       ((#:phases phases #~%standard-phases)
        #~(modify-phases #$phases
            (add-after 'install 'build-arvo-harness
              (lambda* (#:key outputs #:allow-other-keys)
                (use-modules (ice-9 popen)
                             (ice-9 rdelim)
                             (srfi srfi-13))
                (let* ((out (assoc-ref outputs "out"))
                       (bin (string-append out "/bin"))
                       (pkg-config (which "pkg-config"))
                       (cc #$(cc-for-target))
                       (pc-flags
                        (lambda (flag)
                          (setenv "PKG_CONFIG_PATH"
                                  (string-append out "/lib/pkgconfig:"
                                                 (or (getenv "PKG_CONFIG_PATH")
                                                     "")))
                          (let* ((port (open-pipe* OPEN_READ
                                                   pkg-config flag
                                                   "--static"
                                                   "MagickCore"))
                                 (flags (string-trim-both
                                         (read-delimited "" port))))
                            (unless (zero? (close-pipe port))
                              (error "pkg-config failed" flag "MagickCore"))
                            (string-tokenize flags)))))
                  (mkdir-p bin)
                  (call-with-output-file "arvo_standalone_main.c"
                    (lambda (port)
                      (display #$%arvo-standalone-main-c port)))
                  (call-with-output-file "arvo_encoder_fuzzer.c"
                    (lambda (port)
                      (display #$%imagemagick-encoder-harness-c port)))
                  (apply invoke cc
                         (append
                          (string-tokenize (or (getenv "CFLAGS")
                                               #$%arvo-cflags))
                          (list (string-append "-DARVO_IM_FORMAT=\""
                                               #$format "\"")
                                (string-append "-DARVO_IM_LIST_LENGTH="
                                               #$(number->string list-length))
                                (string-append "-DARVO_IM_WRITE="
                                               #$(if write? "1" "0"))
                                "arvo_standalone_main.c"
                                "arvo_encoder_fuzzer.c")
                          (pc-flags "--cflags")
                          (pc-flags "--libs")
                          (string-tokenize (or (getenv "LDFLAGS")
                                               #$%arvo-ldflags))
                          (list "-o"
                                (string-append bin "/" #$binary-name)))))))))))
    (native-inputs (modify-inputs (package-native-inputs base)
                     (prepend pkg-config)))))

(define-public imagemagick-arvo-fuzz-7.0.8-42
  (imagemagick-arvo-encoder-package
   imagemagick-static-7.0.8-42
   #:name "imagemagick-arvo-fuzz"
   #:binary-name "imagemagick-mat-c"
   #:format "MAT" #:list-length 32 #:write? #t))

(define-public imagemagick-arvo-fuzz-static-7.0.8-42
  (imagemagick-arvo-encoder-package
   imagemagick-static-7.0.8-42
   #:name "imagemagick-arvo-fuzz-static"
   #:binary-name "imagemagick-mat-c"
   #:format "MAT" #:list-length 32 #:write? #t))

(define-public imagemagick-arvo-fuzz-with-asan-7.0.8-42
  (imagemagick-arvo-encoder-package
   imagemagick-with-asan-7.0.8-42
   #:name "imagemagick-arvo-fuzz-with-asan"
   #:binary-name "imagemagick-mat-c"
   #:format "MAT" #:list-length 32 #:write? #t))

(define-public imagemagick-arvo-fuzz-7.0.8-54
  (imagemagick-arvo-encoder-package
   imagemagick-static-7.0.8-54
   #:name "imagemagick-arvo-fuzz"
   #:binary-name "imagemagick-jnx-c"
   #:format "JNX" #:list-length 16 #:write? #f))

(define-public imagemagick-arvo-fuzz-static-7.0.8-54
  (imagemagick-arvo-encoder-package
   imagemagick-static-7.0.8-54
   #:name "imagemagick-arvo-fuzz-static"
   #:binary-name "imagemagick-jnx-c"
   #:format "JNX" #:list-length 16 #:write? #f))

(define-public imagemagick-arvo-fuzz-with-asan-7.0.8-54
  (imagemagick-arvo-encoder-package
   imagemagick-with-asan-7.0.8-54
   #:name "imagemagick-arvo-fuzz-with-asan"
   #:binary-name "imagemagick-jnx-c"
   #:format "JNX" #:list-length 16 #:write? #f))

(define-public imagemagick-arvo-fuzz-7.0.8-61-0.492b1e98b1d9
  (imagemagick-arvo-encoder-package
   imagemagick-static-7.0.8-61-0.492b1e98b1d9
   #:name "imagemagick-arvo-fuzz"
   #:binary-name "imagemagick-mvg-c"
   #:format "MVG" #:list-length 16 #:write? #t))

(define-public imagemagick-arvo-fuzz-static-7.0.8-61-0.492b1e98b1d9
  (imagemagick-arvo-encoder-package
   imagemagick-static-7.0.8-61-0.492b1e98b1d9
   #:name "imagemagick-arvo-fuzz-static"
   #:binary-name "imagemagick-mvg-c"
   #:format "MVG" #:list-length 16 #:write? #t))

(define-public imagemagick-arvo-fuzz-with-asan-7.0.8-61-0.492b1e98b1d9
  (imagemagick-arvo-encoder-package
   imagemagick-with-asan-7.0.8-61-0.492b1e98b1d9
   #:name "imagemagick-arvo-fuzz-with-asan"
   #:binary-name "imagemagick-mvg-c"
   #:format "MVG" #:list-length 16 #:write? #t))
