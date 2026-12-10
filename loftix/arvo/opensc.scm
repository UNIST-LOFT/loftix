;;; ARVO vulnerable versions of OpenSC
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo opensc)
  #:use-module (gnu packages autotools)
  #:use-module (gnu packages pkg-config)
  #:use-module (gnu packages security-token)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module (loftix arvo)
  #:export (opensc-arvo-fuzz-0.19.0-0.1be013d08e38
            opensc-arvo-fuzz-static-0.19.0-0.1be013d08e38
            opensc-arvo-fuzz-with-asan-0.19.0-0.1be013d08e38
            opensc-arvo-fuzz-0.19.0-0.8fea658fe9b5
            opensc-arvo-fuzz-static-0.19.0-0.8fea658fe9b5
            opensc-arvo-fuzz-with-asan-0.19.0-0.8fea658fe9b5
            opensc-arvo-fuzz-0.19.0-0.b0241eefa1b4
            opensc-arvo-fuzz-static-0.19.0-0.b0241eefa1b4
            opensc-arvo-fuzz-with-asan-0.19.0-0.b0241eefa1b4
            opensc-arvo-fuzz-0.20.0-0.ee1c8073c2ec
            opensc-arvo-fuzz-static-0.20.0-0.ee1c8073c2ec
            opensc-arvo-fuzz-with-asan-0.20.0-0.ee1c8073c2ec
            opensc-arvo-fuzz-0.21.0
            opensc-arvo-fuzz-static-0.21.0
            opensc-arvo-fuzz-with-asan-0.21.0
            opensc-arvo-fuzz-0.24.0
            opensc-arvo-fuzz-static-0.24.0
            opensc-arvo-fuzz-with-asan-0.24.0))

(define (opensc-fuzz-at-commit version commit checksum targets)
  (package
    (inherit opensc)
    (name "opensc-arvo-fuzz")
    (version version)
    (source
     (arvo-git-origin "opensc" version "https://github.com/OpenSC/OpenSC"
                      commit checksum))
    (inputs
     (modify-inputs (package-inputs opensc)
       (delete "pcsc-lite" "ccid" "readline")))
    (native-inputs (list autoconf automake libtool pkg-config))
    (arguments
     (substitute-keyword-arguments (package-arguments opensc)
       ((#:tests? _ #f) #f)
       ((#:strip-binaries? _ #t) #f)
       ((#:configure-flags _ #~'())
        #~(list "--enable-static" "--disable-shared" "--disable-pcsc"
                "--enable-ctapi" "--enable-fuzzing" "--disable-readline"
                "--disable-doc" "--disable-notify" "--disable-strict"
                (string-append "CC=" #$(cc-for-target))))
       ((#:phases phases #~%standard-phases)
        (with-imported-modules '((loftix transform))
          #~(modify-phases #$phases
              ;; PC/SC is disabled, and git checkouts have no configure yet.
              (delete 'set-default-libpcsclite.so.1-path)
              (replace 'bootstrap
                (lambda _
                  (invoke "autoreconf" "--verbose" "--install" "--force")))
              (add-before 'configure 'set-arvo-flags
                #$(arvo-env-phase
                   #:cflags (string-append %arvo-cflags
                                           " -Wno-deprecated-declarations")
                   #:ldflags %arvo-ldflags))
              ;; Upstream's fuzzing Makefiles already link each C harness and
              ;; all of its support sources (including fuzzer_reader.c).
              ;; Supply only the standalone driver in place of libFuzzer.
              (add-before 'configure 'build-standalone-driver
                (lambda _
                  (call-with-output-file "arvo_standalone_main.c"
                    (lambda (port)
                      (display #$%arvo-standalone-main-c port)))
                  (apply invoke #$(cc-for-target)
                         (append (string-tokenize (getenv "CFLAGS"))
                                 '("-c" "arvo_standalone_main.c"
                                   "-o" "arvo_standalone_main.o")))
                  (setenv "FUZZING_LIBS"
                          (string-append (getcwd) "/arvo_standalone_main.o"))))
              ;; Only build the libraries required by the selected harnesses;
              ;; old PKCS#11 modules require shared-library support.
              (replace 'build
                (lambda _
                  (let ((jobs (number->string (parallel-job-count))))
                    (for-each
                     (lambda (directory)
                       (invoke "make" "-C" (string-append "src/" directory)
                               "-j" jobs))
                     '("common" "scconf" "ui" "pkcs15init" "sm" "libopensc"))
                    (apply invoke "make" "-C" "src/tests/fuzzing" "-j" jobs
                           (map car '#$targets)))))
              (replace 'install
                (lambda* (#:key outputs #:allow-other-keys)
                  ;; Profiles are runtime input to the PKCS#15 init harness.
                  (invoke "make" "-C" "src/pkcs15init" "install-data")
                  (invoke "make" "-C" "etc" "install")
                  (let ((bin (string-append (assoc-ref outputs "out") "/bin")))
                    (mkdir-p bin)
                    (for-each
                     (lambda (target)
                       (copy-file
                        (string-append "src/tests/fuzzing/" (car target))
                        (string-append bin "/" (cadr target))))
                     '#$targets)))))))))))

(define-public opensc-arvo-fuzz-0.19.0-0.1be013d08e38
  (opensc-fuzz-at-commit
   "0.19.0-0.1be013d08e38" "1be013d08e381b2bea21fa97fa5b3584e1245f6d"
   "0wy3cvm0llxhi3nd1yldldry46ldff55c5klc7qwz5vb7wxcldpd"
   '(("fuzz_pkcs15_decode" "opensc-fuzz-pkcs15-decode"))))

(define-public opensc-arvo-fuzz-static-0.19.0-0.1be013d08e38
  (arvo-non-pie-static opensc-arvo-fuzz-0.19.0-0.1be013d08e38))

(define-public opensc-arvo-fuzz-with-asan-0.19.0-0.1be013d08e38
  (arvo-with-asan opensc-arvo-fuzz-0.19.0-0.1be013d08e38))

(define-public opensc-arvo-fuzz-0.19.0-0.8fea658fe9b5
  (opensc-fuzz-at-commit
   "0.19.0-0.8fea658fe9b5" "8fea658fe9b5bdf51de7e321a1a549056ba4b150"
   "00qadgx5ai7bn8jxhir89l6rk6vrbhh93f942h58rb3dkmib2l0h"
   '(("fuzz_pkcs15_reader" "opensc-fuzz-pkcs15-reader"))))

(define-public opensc-arvo-fuzz-static-0.19.0-0.8fea658fe9b5
  (arvo-non-pie-static opensc-arvo-fuzz-0.19.0-0.8fea658fe9b5))

(define-public opensc-arvo-fuzz-with-asan-0.19.0-0.8fea658fe9b5
  (arvo-with-asan opensc-arvo-fuzz-0.19.0-0.8fea658fe9b5))

;; These two harnesses share one source_group_id and one package.
(define-public opensc-arvo-fuzz-0.19.0-0.b0241eefa1b4
  (opensc-fuzz-at-commit
   "0.19.0-0.b0241eefa1b4" "b0241eefa1b47f1420456f5dbc43564d59961a54"
   "12jb0sk2y7kiia97jnxxmbr5wj9pv7xjn12i5ac768yjr8ixphj9"
   '(("fuzz_asn1_print" "opensc-fuzz-asn1-print")
     ("fuzz_asn1_sig_value" "opensc-fuzz-asn1-sig-value"))))

(define-public opensc-arvo-fuzz-static-0.19.0-0.b0241eefa1b4
  (arvo-non-pie-static opensc-arvo-fuzz-0.19.0-0.b0241eefa1b4))

(define-public opensc-arvo-fuzz-with-asan-0.19.0-0.b0241eefa1b4
  (arvo-with-asan opensc-arvo-fuzz-0.19.0-0.b0241eefa1b4))

(define-public opensc-arvo-fuzz-0.20.0-0.ee1c8073c2ec
  (opensc-fuzz-at-commit
   "0.20.0-0.ee1c8073c2ec" "ee1c8073c2ecd0d7644d64ef3f2a2be4b5752c6e"
   "1ac41vjdmbxyk641lhzzhv2c6yy5x81mxdk26vqi3dqp7p5dfqbc"
   '(("fuzz_pkcs15_reader" "opensc-fuzz-pkcs15-reader"))))

(define-public opensc-arvo-fuzz-static-0.20.0-0.ee1c8073c2ec
  (arvo-non-pie-static opensc-arvo-fuzz-0.20.0-0.ee1c8073c2ec))

(define-public opensc-arvo-fuzz-with-asan-0.20.0-0.ee1c8073c2ec
  (arvo-with-asan opensc-arvo-fuzz-0.20.0-0.ee1c8073c2ec))

(define-public opensc-arvo-fuzz-0.21.0
  (opensc-fuzz-at-commit
   "0.21.0" "30180986a08cf71fe4af4b50251a8bb5b1ab95af"
   "1slvs2gx6q8fizlc5bhg1nr0llsi766blkz86xgc7fs8b81rycrs"
   '(("fuzz_pkcs15_reader" "opensc-fuzz-pkcs15-reader"))))

(define-public opensc-arvo-fuzz-static-0.21.0
  (arvo-non-pie-static opensc-arvo-fuzz-0.21.0))

(define-public opensc-arvo-fuzz-with-asan-0.21.0
  (arvo-with-asan opensc-arvo-fuzz-0.21.0))

(define-public opensc-arvo-fuzz-0.24.0
  (opensc-fuzz-at-commit
   "0.24.0" "f15d0c5295f3247ae56bf976cf411fec4b47b6ec"
   "1qcf43a901nj4p798sqy96jvp9s78m6sb89lh807vd80h1pv8sfn"
   '(("fuzz_pkcs15init" "opensc-fuzz-pkcs15init"))))

(define-public opensc-arvo-fuzz-static-0.24.0
  (arvo-non-pie-static opensc-arvo-fuzz-0.24.0))

(define-public opensc-arvo-fuzz-with-asan-0.24.0
  (arvo-with-asan opensc-arvo-fuzz-0.24.0))
