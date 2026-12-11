;;; ARVO vulnerable versions of LibreDWG
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo libredwg)
  #:use-module (gnu packages autotools)
  #:use-module (gnu packages engineering)
  #:use-module (gnu packages pkg-config)
  #:use-module (gnu packages texinfo)
  #:use-module (gnu packages xml)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module (loftix arvo)
  #:export (libredwg-0.12.4-0.1d691254204d
            libredwg-static-0.12.4-0.1d691254204d
            libredwg-with-asan-0.12.4-0.1d691254204d
            libredwg-arvo-fuzz-0.12.4-0.1d691254204d
            libredwg-arvo-fuzz-static-0.12.4-0.1d691254204d
            libredwg-arvo-fuzz-with-asan-0.12.4-0.1d691254204d
            libredwg-0.12.5-0.5363f2eaaa83
            libredwg-static-0.12.5-0.5363f2eaaa83
            libredwg-with-asan-0.12.5-0.5363f2eaaa83))

;;; Vulnerable source commits from docs/work/plans/libredwg_versions.json.
;;; Both are checked out with the jsmn submodule, which configure.ac embeds
;;; through ../jsmn/jsmn.h in src/in_json.c.

(define %libredwg-0.12.4-commit
  "1d691254204db38d1473e050776346b7de751ce8")

(define %libredwg-0.12.5-commit
  "5363f2eaaa83a7692652a019e475e9259ce49422")

(define* (libredwg-at-commit commit version tarball-version checksum)
  "Return the LibreDWG revision COMMIT, versioned VERSION.
The checkout has no .git directory, so build-aux/git-version-gen needs a
.tarball-version file; TARBALL-VERSION supplies the autotools-safe version
string while VERSION matches docs/work/plans/libredwg_versions.json."
  (package
    (inherit libredwg)
    (version version)
    (source
     (arvo-git-origin "libredwg" version
                      "https://github.com/LibreDWG/libredwg"
                      commit checksum
                      #:recursive? #t))
    (native-inputs
     (modify-inputs (package-native-inputs libredwg)
       (prepend autoconf automake libtool texinfo)))
    (arguments
     (substitute-keyword-arguments (package-arguments libredwg)
       ;; Upstream disables write support because its test suite fails, but
       ;; dxf2dwg (the ARVO target that parses the DXF PoC) is only built
       ;; with write support enabled.  Drop that flag instead of appending.
       ((#:configure-flags _)
        #~(list "--enable-release"
                "--disable-bindings"))
       ((#:phases phases #~%standard-phases)
        (with-imported-modules '((loftix transform))
          #~(modify-phases #$phases
              ;; autogen.sh would try `git fetch --tags'; write the version
              ;; file it looks for instead and regenerate the build system.
              (delete 'bootstrap)
              (add-after 'unpack 'set-arvo-tarball-version
                (lambda _
                  ;; Guix builds have no /bin/sh: configure.ac calls this
                  ;; script through m4_esyscmd, so its shebang must point to
                  ;; the build environment before autoreconf regenerates
                  ;; 'configure'.
                  (patch-shebang "build-aux/git-version-gen")
                  (call-with-output-file ".tarball-version"
                    (lambda (port)
                      (display #$tarball-version port)))
                  (call-with-output-file ".version"
                    (lambda (port)
                      (display #$tarball-version port)))
                  (invoke "autoreconf" "--install" "--symlink" "-I" "m4")))
              ;; Every variant (bare, -static, -with-asan) must compile under
              ;; GCC 14+; these are source-compatibility flags, not
              ;; instrumentation, so the bare package gets them too.
              (add-before 'configure 'set-arvo-compat-cflags
                #$(arvo-env-phase)))))
       ((#:tests? _ #f) #f)))))

(define-public libredwg-0.12.4-0.1d691254204d
  (libredwg-at-commit %libredwg-0.12.4-commit
                      "0.12.4-0.1d691254204d" "0.12.4"
                      "0g3vsbib9l9n2g92gqrgn30069nzihxjr7f95ji2ydq971150h66"))

(define-public libredwg-static-0.12.4-0.1d691254204d
  (arvo-non-pie-static libredwg-0.12.4-0.1d691254204d))

(define-public libredwg-with-asan-0.12.4-0.1d691254204d
  (arvo-with-asan libredwg-0.12.4-0.1d691254204d))

;; CVE-2021-45950 requires the in-tree pure-C OSS-Fuzz harness
;; (examples/llvmfuzz.c): CLI tools reject the truncated DXF input on
;; parse error before the encode/free path reached by llvmfuzz.c.
(define* (libredwg-arvo-fuzz-package base #:key name)
  (package
    (inherit base)
    (name name)
    (arguments
     (substitute-keyword-arguments (package-arguments base)
       ((#:configure-flags flags #~'())
        #~(append #$flags '("--enable-static" "--disable-shared")))
       ((#:phases phases #~%standard-phases)
        #~(modify-phases #$phases
            (add-after 'install 'build-arvo-harness
              (lambda* (#:key outputs #:allow-other-keys)
                (use-modules (srfi srfi-13))
                (let* ((out (assoc-ref outputs "out"))
                       (bin (string-append out "/bin"))
                       (cc #$(cc-for-target)))
                  (mkdir-p bin)
                  (call-with-output-file "arvo_standalone_main.c"
                    (lambda (port)
                      (display #$%arvo-standalone-main-c port)))
                  (apply invoke cc
                         (append
                          (string-tokenize (or (getenv "CFLAGS")
                                               #$%arvo-cflags))
                          (list "-Iinclude" "-Isrc"
                                "examples/llvmfuzz.c"
                                "arvo_standalone_main.c"
                                "src/.libs/libredwg.a"
                                "-lm")
                          (string-tokenize (or (getenv "LDFLAGS")
                                               #$%arvo-ldflags))
                          (list "-o" (string-append bin "/llvmfuzz")))))))))))))

(define-public libredwg-arvo-fuzz-0.12.4-0.1d691254204d
  (libredwg-arvo-fuzz-package libredwg-static-0.12.4-0.1d691254204d
                              #:name "libredwg-arvo-fuzz"))

(define-public libredwg-arvo-fuzz-static-0.12.4-0.1d691254204d
  (libredwg-arvo-fuzz-package libredwg-static-0.12.4-0.1d691254204d
                              #:name "libredwg-arvo-fuzz-static"))

(define-public libredwg-arvo-fuzz-with-asan-0.12.4-0.1d691254204d
  (libredwg-arvo-fuzz-package libredwg-with-asan-0.12.4-0.1d691254204d
                              #:name "libredwg-arvo-fuzz-with-asan"))

(define-public libredwg-0.12.5-0.5363f2eaaa83
  (libredwg-at-commit %libredwg-0.12.5-commit
                      "0.12.5-0.5363f2eaaa83" "0.12.5"
                      "035hhhi80bpmqllklhcak53qm4vxqy3k1vykrp37l4fvyq5dsx53"))

(define-public libredwg-static-0.12.5-0.5363f2eaaa83
  (arvo-non-pie-static libredwg-0.12.5-0.5363f2eaaa83))

(define-public libredwg-with-asan-0.12.5-0.5363f2eaaa83
  (arvo-with-asan libredwg-0.12.5-0.5363f2eaaa83))
