;;; ARVO vulnerable version of MuPDF
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo mupdf)
  #:use-module (gnu packages pdf)
  #:use-module (gnu packages pkg-config)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module (loftix arvo)
  #:export (mupdf-1.12.0-0.80b591850303
            mupdf-static-1.12.0-0.80b591850303
            mupdf-with-asan-1.12.0-0.80b591850303))

(define-public mupdf-1.12.0-0.80b591850303
  (package
    (inherit mupdf)
    (version "1.12.0-0.80b591850303")
    (source
     (arvo-git-origin "mupdf" version
                      "https://github.com/ArtifexSoftware/mupdf.git"
                      "80b59185030368fecf38d9abe13ffb0302a60c2a"
                      "0dc8mqi5kb9lv1bz0fj1qzw1yxyvkjdl7bi8ydg1gkv9h6s3vmf4"
                      #:recursive? #t))
    (inputs
     (modify-inputs (package-inputs mupdf)
       (delete "brotli" "curl" "libxrandr" "libxi" "freeglut"
               "gumbo-parser" "harfbuzz" "leptonica" "libx11" "libxext"
               "openssl" "tesseract-ocr")))
    (native-inputs (list pkg-config))
    (arguments
     (list
      #:tests? #f
      #:strip-binaries? #f
      #:make-flags
      #~(list "verbose=yes"
              (string-append "CC=" #$(cc-for-target))
              "build=debug"
              "shared=no"
              (string-append "XCFLAGS=" #$%arvo-cflags)
              (string-append "XLDFLAGS=" #$%arvo-ldflags)
              "HAVE_GLUT=no" "HAVE_X11=no" "HAVE_CURL=no"
              "USE_SYSTEM_FREETYPE=yes"
              "USE_SYSTEM_JBIG2DEC=yes"
              "USE_SYSTEM_LIBJPEG=yes"
              "USE_SYSTEM_OPENJPEG=yes"
              "USE_SYSTEM_ZLIB=yes"
              ;; 1.12 predates these optional system-library switches.
              "USE_SYSTEM_BROTLI=no" "USE_SYSTEM_GUMBO=no"
              "USE_SYSTEM_LEPTONICA=no" "USE_SYSTEM_TESSERACT=no"
              "USE_SYSTEM_GLUT=no" "USE_SYSTEM_CURL=no"
              "USE_SYSTEM_JPEGXR=no" "USE_SYSTEM_LCMS2=no"
              ;; Keep the bundled, allocator-customized static HarfBuzz:
              ;; the system library brings a dynamic C++ runtime.
              "USE_SYSTEM_HARFBUZZ=no"
              (string-append "prefix=" #$output))
      #:phases
      (with-imported-modules '((loftix transform))
        #~(modify-phases %standard-phases
            (add-after 'unpack 'use-system-libraries
              (lambda _
                ;; This revision selects system libraries by the absence of
                ;; bundled sources, rather than USE_SYSTEM_* variables.
                (for-each delete-file-recursively
                          '("thirdparty/freetype" "thirdparty/jbig2dec"
                            "thirdparty/libjpeg" "thirdparty/openjpeg"
                            "thirdparty/zlib" "thirdparty/curl"
                            "thirdparty/freeglut"))
                ;; System OpenJPEG exports shared symbols; OPJ_STATIC marks
                ;; the declarations hidden and prevents resolving them.
                (substitute* "source/fitz/load-jpx.c"
                  (("^#define OPJ_STATIC") ""))))
            ;; There is no configure script.  Prepare make's environment in
            ;; this phase, retaining the shared transformations' phase anchor.
            ;; 1.12 uses LDFLAGS directly rather than XLDFLAGS.
            (replace 'configure #$(arvo-env-phase))))))))

(define-public mupdf-static-1.12.0-0.80b591850303
  (arvo-non-pie-static mupdf-1.12.0-0.80b591850303 #:static-flags '()))

(define-public mupdf-with-asan-1.12.0-0.80b591850303
  (arvo-with-asan mupdf-1.12.0-0.80b591850303))
