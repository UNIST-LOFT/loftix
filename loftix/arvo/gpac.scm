;;; ARVO vulnerable versions of GPAC
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo gpac)
  #:use-module (gnu packages compression)
  #:use-module (gnu packages pkg-config)
  #:use-module (gnu packages video)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module (loftix arvo)
  #:export (gpac-1.0.1-0.d443c0a7b34b
            gpac-static-1.0.1-0.d443c0a7b34b
            gpac-with-asan-1.0.1-0.d443c0a7b34b
            gpac-2.2.0
            gpac-static-2.2.0
            gpac-with-asan-2.2.0))

(define (gpac-at-commit commit version checksum)
  (package
    (inherit gpac)
    (version version)
    (source
     (arvo-git-origin "gpac" version "https://github.com/gpac/gpac"
                      commit checksum))
    ;; MP4Box's file parsers need zlib, not playback or codec libraries.
    (inputs (list zlib))
    (native-inputs (list pkg-config))
    (arguments
     (substitute-keyword-arguments (package-arguments gpac)
       ((#:configure-flags flags #~'())
        #~(append #$flags
                  '("--disable-x11" "--disable-ssl" "--disable-platinum")))
       ((#:phases phases #~%standard-phases)
        #~(modify-phases #$phases
            (replace 'configure
              (lambda* (#:key outputs configure-flags #:allow-other-keys)
                ;; Unlike Autoconf, GPAC resets CFLAGS.  Pass the helper's
                ;; environment through its explicit extra-flags switches.
                (apply invoke "./configure"
                       (string-append "--prefix=" (assoc-ref outputs "out"))
                       (string-append "--extra-cflags="
                                      (or (getenv "CFLAGS") ""))
                       (string-append "--extra-ldflags="
                                      (or (getenv "LDFLAGS") ""))
                       configure-flags)))
            (replace 'install
              (lambda* (#:key outputs #:allow-other-keys)
                ;; Upstream install unconditionally installs libgpac.so,
                ;; even when --static-build produced only the archive.
                (let ((out (assoc-ref outputs "out")))
                  (install-file "bin/gcc/MP4Box" (string-append out "/bin"))
                  (for-each
                   (lambda (library)
                     (install-file library (string-append out "/lib")))
                   (find-files "bin/gcc" "^libgpac.*\\.(a|so(\\..*)?)$")))))))))))

(define-public gpac-1.0.1-0.d443c0a7b34b
  (gpac-at-commit "d443c0a7b34bb1d2bad027176e8d1d2e44a9c35c"
                  "1.0.1-0.d443c0a7b34b"
                  "0fcf0djcf5nj9n93giq6ibzl2hvm6fjsvnavgc7vacd5vhnddg2b"))

(define-public gpac-static-1.0.1-0.d443c0a7b34b
  (arvo-non-pie-static gpac-1.0.1-0.d443c0a7b34b
                       #:static-flags '("--static-build")))

(define-public gpac-with-asan-1.0.1-0.d443c0a7b34b
  (arvo-with-asan gpac-1.0.1-0.d443c0a7b34b))

(define-public gpac-2.2.0
  (gpac-at-commit "ab012bbfba2c1fdcc4ff60052ce127fe84c7c286"
                  "2.2.0"
                  "015k623v8nk24am18gf8ksbw1zm70x7151ifyya0r066f96rfslv"))

(define-public gpac-static-2.2.0
  (arvo-non-pie-static gpac-2.2.0 #:static-flags '("--static-build")))

(define-public gpac-with-asan-2.2.0
  (arvo-with-asan gpac-2.2.0))
