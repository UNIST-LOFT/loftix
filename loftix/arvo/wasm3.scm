;;; ARVO vulnerable version of wasm3
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo wasm3)
  #:use-module (gnu packages web)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module (loftix arvo)
  #:export (wasm3-0.5.0
            wasm3-static-0.5.0
            wasm3-with-asan-0.5.0
            wasm3-arvo-fuzz-0.5.0
            wasm3-arvo-fuzz-static-0.5.0
            wasm3-arvo-fuzz-with-asan-0.5.0))

(define-public wasm3-0.5.0
  (package
    (inherit wasm3)
    (version "0.5.0")
    (source
     (arvo-git-origin "wasm3" version "https://github.com/wasm3/wasm3"
                      "6b8bcb1e07bf26ebef09a7211b0a37a446eafd52"
                      "07zzmk776j8ydyxhrnnjiscbhhmz182a62r6aix6kfk5kq2cwia2"))))

(define-public wasm3-static-0.5.0
  (arvo-non-pie-static wasm3-0.5.0))

(define-public wasm3-with-asan-0.5.0
  (arvo-with-asan wasm3-0.5.0))

;; CVE-2021-45929 and CVE-2021-45946 require the in-tree OSS-Fuzz C harness
;; (platforms/app_fuzz/fuzzer.c): the wasm3 CLI aborts during repl_load on
;; parse errors before CompileBlock is reached, whereas fuzzer.c proceeds
;; whenever m3_ParseModule yields a non-NULL module.
(define* (wasm3-arvo-fuzz-package base #:key name)
  (package
    (inherit base)
    (name name)
    (arguments
     (substitute-keyword-arguments (package-arguments base)
       ((#:configure-flags flags #~'())
        #~(cons* "-DBUILD_WASI=none"
                 "-DCMAKE_INTERPROCEDURAL_OPTIMIZATION=OFF"
                 (delete "-DBUILD_WASI=simple" #$flags)))
       ((#:phases phases #~%standard-phases)
        #~(modify-phases #$phases
            (add-after 'install 'build-arvo-harness
              (lambda* (#:key outputs #:allow-other-keys)
                (use-modules (srfi srfi-13))
                (let* ((out (assoc-ref outputs "out"))
                       (bin (string-append out "/bin"))
                       (cc #$(cc-for-target)))
                  (mkdir-p bin)
                  ;; In v0.5.0, platforms/app_fuzz/fuzzer.c still had the
                  ;; m3_CallV(f, 10) call commented out; OSS-Fuzz (commit
                  ;; 6348cbc5) uncommented it so CompileBlock is exercised.
                  (copy-file "../source/platforms/app_fuzz/fuzzer.c"
                             "arvo_fuzzer.c")
                  (substitute* "arvo_fuzzer.c"
                    (("/\\* TODO:") "")
                    (("\\}\\*/") "}"))
                  (call-with-output-file "arvo_standalone_main.c"
                    (lambda (port)
                      (display #$%arvo-standalone-main-c port)))
                  (apply invoke cc
                         (append
                          (string-tokenize (or (getenv "CFLAGS")
                                               #$%arvo-cflags))
                          (list "-I../source/source"
                                "arvo_fuzzer.c"
                                "arvo_standalone_main.c"
                                "source/libm3.a"
                                "-lm")
                          (string-tokenize (or (getenv "LDFLAGS")
                                               #$%arvo-ldflags))
                          (list "-o" (string-append bin "/fuzzer")))))))))))))

(define-public wasm3-arvo-fuzz-0.5.0
  (wasm3-arvo-fuzz-package wasm3-static-0.5.0
                           #:name "wasm3-arvo-fuzz"))

(define-public wasm3-arvo-fuzz-static-0.5.0
  (wasm3-arvo-fuzz-package wasm3-static-0.5.0
                           #:name "wasm3-arvo-fuzz-static"))

(define-public wasm3-arvo-fuzz-with-asan-0.5.0
  (wasm3-arvo-fuzz-package wasm3-with-asan-0.5.0
                           #:name "wasm3-arvo-fuzz-with-asan"))
