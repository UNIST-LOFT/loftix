;;; ARVO benchmark helpers and registry for Loftix
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo)
  #:use-module (guix build-system)
  #:use-module (guix gexp)
  #:use-module (guix git-download)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:export (arvo-non-pie-static
            arvo-with-asan
            arvo-git-origin
            arvo-env-phase
            %arvo-standalone-main-c
            %arvo-cflags
            %arvo-ldflags
            %arvo-buggy-packages))

;;; Commentary:
;;;
;;; Every ARVO target must satisfy four ELF invariants: x86-64, non-PIE
;;; (ET_EXEC), dynamically linked against glibc, and the project's own
;;; library statically linked into the main executable.  The helpers below
;;; turn a regular Guix package into such a build; per-project modules in
;;; (loftix arvo PROJECT) only pin the vulnerable source.
;;;
;;; Code:

(define %arvo-cflags
  ;; GCC 14+ promoted several diagnostics to errors and -fno-common is now
  ;; the default; old C projects need the compatibility flags documented in
  ;; docs/03_PHASE3_GUIX_PACKAGING.md section 5.
  "-O2 -g -fno-pie -fcommon \
-Wno-error=implicit-function-declaration \
-Wno-error=incompatible-pointer-types \
-Wno-error=int-conversion")

(define %arvo-ldflags "-no-pie")

(define* (arvo-env-phase #:key (cflags %arvo-cflags) (ldflags %arvo-ldflags))
  "Return a build phase that appends CFLAGS and LDFLAGS to the environment
before 'configure' runs.  CMake and Meson read these variables when they
generate the build files, and Autoconf records them in its Makefiles."
  #~(lambda _
      (use-modules (loftix transform))
      (append-env "CFLAGS" #$cflags #f)
      (append-env "LDFLAGS" #$ldflags #f)))

(define* (arvo-git-origin name version url commit checksum
                          #:key (patches '()) (snippet #f) (recursive? #f))
  "Return a reproducible git-fetch origin pinned to COMMIT."
  (origin
    (method git-fetch)
    (uri (git-reference
          (url url)
          (commit commit)
          (recursive? recursive?)))
    (file-name (git-file-name name version))
    (sha256 (base32 checksum))
    (patches patches)
    (snippet snippet)))

(define (arvo-system-arguments base static-flags)
  "Return the package arguments of BASE with the ELF-invariant flags added."
  (case (build-system-name (package-build-system base))
    ((cmake)
     (substitute-keyword-arguments (package-arguments base)
       ((#:configure-flags flags #~'())
        #~(append #$flags
                  '("-DBUILD_SHARED_LIBS=OFF"
                    "-DCMAKE_POSITION_INDEPENDENT_CODE=OFF")))
       ((#:phases phases #~%standard-phases)
        (with-imported-modules '((loftix transform))
          #~(modify-phases #$phases
              (add-before 'configure 'set-arvo-non-pie
                #$(arvo-env-phase)))))
       ((#:strip-binaries? _ #t) #f)
       ((#:tests? _ #f) #f)))
    ((meson)
     (substitute-keyword-arguments (package-arguments base)
       ((#:configure-flags flags #~'())
        #~(append #$flags
                  '("-Ddefault_library=static"
                    "-Db_pie=false")))
       ((#:phases phases #~%standard-phases)
        (with-imported-modules '((loftix transform))
          #~(modify-phases #$phases
              (add-before 'configure 'set-arvo-non-pie
                #$(arvo-env-phase)))))
       ((#:strip-binaries? _ #t) #f)
       ((#:tests? _ #f) #f)))
    (else                               ;gnu-build-system and friends
     (substitute-keyword-arguments (package-arguments base)
       ((#:configure-flags flags #~'())
        #~(append #$flags (list #$@static-flags)))
       ((#:phases phases #~%standard-phases)
        (with-imported-modules '((loftix transform))
          #~(modify-phases #$phases
              (add-before 'configure 'set-arvo-non-pie
                #$(arvo-env-phase)))))
       ((#:strip-binaries? _ #t) #f)
       ((#:tests? _ #f) #f)))))

(define* (arvo-non-pie-static base
                              #:key
                              (static-flags '("--enable-static"
                                              "--disable-shared"))
                              (name-suffix "-static"))
  "Transform BASE into a BinRadar/QASan-compatible package: non-PIE
\(ET_EXEC), project-internal libraries linked statically into the main
executables, libc still dynamically linked (for LD_PRELOAD=libqasan.so),
tests disabled, debug symbols preserved."
  (package
    (inherit base)
    (name (string-append (package-name base) name-suffix))
    (arguments (arvo-system-arguments base static-flags))))

(define (arvo-with-asan base)
  "Transform BASE into a compiler-ASan variant for guix expose sanity checks."
  (package
    (inherit base)
    (name (string-append (package-name base) "-with-asan"))
    (arguments
     (substitute-keyword-arguments (package-arguments base)
       ((#:phases phases #~%standard-phases)
        (with-imported-modules '((loftix transform))
          #~(modify-phases #$phases
              (add-before 'configure 'set-arvo-asan
                (lambda _
                  (use-modules (loftix transform))
                  ;; Same source-compatibility flags as the static build:
                  ;; old C projects do not compile cleanly under GCC 14+
                  ;; without them, and the sanitizer is only additive.
                  (append-env "CFLAGS"
                              (string-append #$%arvo-cflags
                                             " -fsanitize=address")
                              #f)
                  (append-env "LDFLAGS" "-fsanitize=address" #f)
                  (setenv "ASAN_OPTIONS" "detect_leaks=0"))))))
       ((#:strip-binaries? _ #t) #f)
       ((#:tests? _ #f) #f)))))

(define %arvo-standalone-main-c
  "#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

extern int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size);

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, \"usage: %s <input-file>\\n\", argv[0]);
        return 2;
    }
    FILE *fp = fopen(argv[1], \"rb\");
    if (!fp) {
        perror(\"fopen\");
        return 2;
    }
    if (fseek(fp, 0, SEEK_END) != 0) {
        fclose(fp);
        return 2;
    }
    long fsz = ftell(fp);
    if (fsz < 0) {
        fclose(fp);
        return 2;
    }
    rewind(fp);
    size_t sz = (size_t)fsz;
    uint8_t *buf = (uint8_t *)malloc(sz > 0 ? sz : 1);
    if (!buf) {
        fclose(fp);
        return 2;
    }
    if (sz > 0 && fread(buf, 1, sz, fp) != sz) {
        free(buf);
        fclose(fp);
        return 2;
    }
    fclose(fp);
    int rc = LLVMFuzzerTestOneInput(buf, sz);
    free(buf);
    return rc;
}
")

;; ARVO reproducers verified by docs/scripts/04_verify_elf_and_qasan.py:
;; ELF invariants + BinRadar QASan + Taosc QASan + fault frame in the
;; ARVO crash report. PoCs live under bugs/cve/<year>/<number>/.
(define %arvo-buggy-packages
  '(
    ("c-blosc2-arvo-fuzz"
     (("CVE-2020-29367" "0-0.d9a951facac6" "asan")
      ("compress_fuzzer" "~a"
       "cve/2020/29367/arvo-42488251.bin"))
     (("CVE-2023-37186" "2.9.2" "asan")
      ("decompress_chunk_fuzzer" "~a"
       "cve/2023/37186/arvo-42515518.bin"))
     (("CVE-2024-3203" "2.9.2" "asan")
      ("decompress_chunk_fuzzer" "~a"
       "cve/2024/3203/arvo-42517712.bin"))
    )
    ("curl-arvo-fuzz"
     (("CVE-2018-1000122" "7.58.0" "asan")
      ("curl_fuzzer_rtsp" "~a"
       "cve/2018/1000122/arvo-42530888.bin"))
     (("CVE-2018-1000301" "7.59.0-0.7750b14be12a" "asan")
      ("curl_fuzzer_rtsp" "~a"
       "cve/2018/1000301/arvo-42537800.bin"))
    )
    ("ffmpeg"
     (("CVE-2020-35965" "4.4-dev-0.a406dde1d21b" "asan")
      ("ffmpeg" "-nostdin -f exr_pipe -i ~a -f null -"
       "cve/2020/35965/arvo-42488351.bin"))
     (("CVE-2024-22862" "6.1-dev-0.e8a63b4763bf" "asan")
      ("ffmpeg" "-nostdin -i ~a -f null -"
       "cve/2024/22862/arvo-42527871.bin"))
     (("CVE-2024-31581" "6.1-dev-0.f00222e81f7d" "asan")
      ("ffmpeg" "-nostdin -i ~a -f null -"
       "cve/2024/31581/arvo-42528415.bin"))
    )
    ("ffmpeg-arvo-fuzz"
     (("CVE-2017-9994" "3.4-dev-0.3624d45ddbe9" "asan")
      ("ffmpeg_AV_CODEC_ID_WEBP_fuzzer" "~a"
       "cve/2017/9994/arvo-42474806.bin"))
     (("CVE-2017-9995" "3.4-dev-0.3624d45ddbe9" "asan")
      ("ffmpeg_AV_CODEC_ID_SCPR_fuzzer" "~a"
       "cve/2017/9995/arvo-42475294.bin"))
     (("CVE-2017-9996" "3.4-dev-0.3624d45ddbe9" "asan")
      ("ffmpeg_AV_CODEC_ID_CDXL_fuzzer" "~a"
       "cve/2017/9996/arvo-42474183.bin"))
     (("CVE-2019-11338" "4.2-dev-0.6dc1da416e14" "asan")
      ("ffmpeg_AV_CODEC_ID_HEVC_fuzzer" "~a"
       "cve/2019/11338/arvo-42474256.bin"))
     (("CVE-2019-11339" "4.1-dev-0.844ff494696e" "asan")
      ("ffmpeg_AV_CODEC_ID_MPEG4_fuzzer" "~a"
       "cve/2019/11339/arvo-42473419.bin"))
     (("CVE-2019-17542" "4.2-dev-0.dd357d76e5fa" "asan")
      ("ffmpeg_AV_CODEC_ID_VQA_fuzzer" "~a"
       "cve/2019/17542/arvo-42476560.bin"))
     (("CVE-2020-12284" "4.3-dev-0.9f7b2b37e3c6" "asan")
      ("ffmpeg_BSF_TRACE_HEADERS_fuzzer" "~a"
       "cve/2020/12284/arvo-42480798.bin"))
     (("CVE-2020-35964" "4.4-dev-0.6bdfea8d4b36" "asan")
      ("ffmpeg_dem_VIVIDAS_fuzzer" "~a"
       "cve/2020/35964/arvo-42488451.bin"))
     (("CVE-2023-46407" "6.1-dev-0.e8a63b4763bf" "asan")
      ("ffmpeg_IO_DEMUXER_fuzzer" "~a"
       "cve/2023/46407/arvo-42528991.bin"))
     (("CVE-2024-22860" "6.1-dev-0.e8a63b4763bf" "asan")
      ("ffmpeg_dem_JPEGXL_ANIM_fuzzer" "~a"
       "cve/2024/22860/arvo-42527734.bin"))
    )
    ("freetype2-arvo-fuzz"
     (("CVE-2016-10328" "2.7-0.3bd79cc25749" "asan")
      ("freetype2-ftfuzzer-c" "~a"
       "cve/2016/10328/arvo-42490980.bin"))
     (("CVE-2017-7857" "2.7.1-0.27fee7f8c6ae" "asan")
      ("freetype2-ftfuzzer-c" "~a"
       "cve/2017/7857/arvo-42539076.bin"))
     (("CVE-2017-7858" "2.7.1-0.27fee7f8c6ae" "asan")
      ("freetype2-ftfuzzer-c" "~a"
       "cve/2017/7858/arvo-42538854.bin"))
     (("CVE-2017-7864" "2.7.1-0.fa437d8d3c38" "asan")
      ("freetype2-ftfuzzer-c" "~a"
       "cve/2017/7864/arvo-42515416.bin"))
    )
    ("gpac"
     (("CVE-2021-31255" "1.0.1-0.d443c0a7b34b" "asan")
      ("MP4Box" "-info ~a"
       "cve/2021/31255/arvo-42494318.mp4"))
     (("CVE-2021-40569" "1.0.1-0.d443c0a7b34b" "asan")
      ("MP4Box" "-info ~a"
       "cve/2021/40569/arvo-42494317.mp4"))
     (("CVE-2023-0358" "2.2.0" "asan")
      ("MP4Box" "-info ~a"
       "cve/2023/0358/arvo-42518828.mp4"))
    )
    ("imagemagick"
     (("CVE-2020-13902" "7.0.10-19" "asan")
      ("magick" "-limit memory 1000000000 -limit map 500000000 -limit width 2048 -limit height 2048 -limit list-length 16 ~a TIFF:/dev/null"
       "cve/2020/13902/arvo-42482117.tif"))
    )
    ("imagemagick-arvo-fuzz"
     (("CVE-2019-15140" "7.0.8-42" "asan")
      ("imagemagick-mat-c" "~a"
       "cve/2019/15140/arvo-42474040.mat"))
     (("CVE-2019-17541" "7.0.8-54" "asan")
      ("imagemagick-jnx-c" "~a"
       "cve/2019/17541/arvo-42476458.jnx"))
     (("CVE-2019-17547" "7.0.8-61-0.492b1e98b1d9" "asan")
      ("imagemagick-mvg-c" "~a"
       "cve/2019/17547/arvo-42477247.mvg"))
    )
    ("leptonica-arvo-fuzz"
     (("CVE-2020-36278" "1.79.0-0.56315e1081ef" "asan")
      ("ccbord_fuzzer" "~a"
       "cve/2020/36278/arvo-42484909.bin"))
     (("CVE-2020-36281" "1.79.0-0.695ff35cab05" "asan")
      ("colorquant_fuzzer" "~a"
       "cve/2020/36281/arvo-42483473.bin"))
    )
    ("libarchive"
     (("CVE-2020-9308" "3.4.1" "asan")
      ("bsdtar" "-xOf ~a"
       "cve/2020/9308/arvo-42481604.bin"))
    )
    ("libarchive-arvo-fuzz"
     (("CVE-2024-57970" "3.7.5-0.40ff837717b8" "asan")
      ("libarchive_fuzzer" "~a"
       "cve/2024/57970/arvo-373610438.bin"))
     (("CVE-2025-5915" "3.7.5" "asan")
      ("libarchive_fuzzer" "~a"
       "cve/2025/5915/arvo-42536665.bin"))
    )
    ("libredwg"
     (("CVE-2023-36272" "0.12.5-0.5363f2eaaa83" "asan")
      ("dxf2dwg" "-y -o /dev/null ~a"
       "cve/2023/36272/arvo-42522842.dxf"))
    )
    ("mupdf"
     (("CVE-2018-1000039" "1.12.0-0.80b591850303" "asan")
      ("mutool" "draw -F png -o /dev/null ~a"
       "cve/2018/1000039/arvo-42519882.pdf"))
    )
    ("opensc-arvo-fuzz"
     (("CVE-2019-15945" "0.19.0-0.b0241eefa1b4" "asan")
      ("opensc-fuzz-asn1-print" "~a"
       "cve/2019/15945/arvo-42477333.bin"))
     (("CVE-2019-15946" "0.19.0-0.b0241eefa1b4" "asan")
      ("opensc-fuzz-asn1-sig-value" "~a"
       "cve/2019/15946/arvo-42477340.bin"))
     (("CVE-2019-20792" "0.19.0-0.8fea658fe9b5" "asan")
      ("opensc-fuzz-pkcs15-reader" "~a"
       "cve/2019/20792/arvo-42480215.bin"))
     (("CVE-2020-26570" "0.20.0-0.ee1c8073c2ec" "asan")
      ("opensc-fuzz-pkcs15-reader" "~a"
       "cve/2020/26570/arvo-42485889.bin"))
     (("CVE-2021-34193" "0.21.0" "asan")
      ("opensc-fuzz-pkcs15-reader" "~a"
       "cve/2021/34193/arvo-42492330.bin"))
     (("CVE-2021-42778" "0.21.0" "asan")
      ("opensc-fuzz-pkcs15-reader" "~a"
       "cve/2021/42778/arvo-42490187.bin"))
     (("CVE-2021-42779" "0.21.0" "asan")
      ("opensc-fuzz-pkcs15-reader" "~a"
       "cve/2021/42779/arvo-42490918.bin"))
     (("CVE-2024-1454" "0.24.0" "asan")
      ("opensc-fuzz-pkcs15init" "~a"
       "cve/2024/1454/arvo-42530963.bin"))
    )
    ("wasm3"
     (("CVE-2021-38592" "0.5.0" "asan")
      ("wasm3" "--stack-size 128 --func fib ~a 10"
       "cve/2021/38592/arvo-42496153.wasm"))
    )
   ))
