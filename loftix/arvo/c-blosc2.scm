;;; ARVO vulnerable versions of C-Blosc2
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo c-blosc2)
  #:use-module (gnu packages compression)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module (loftix arvo)
  #:export (c-blosc2-arvo-fuzz-0-0.d9a951facac6
            c-blosc2-arvo-fuzz-static-0-0.d9a951facac6
            c-blosc2-arvo-fuzz-with-asan-0-0.d9a951facac6
            c-blosc2-arvo-fuzz-2.9.2
            c-blosc2-arvo-fuzz-static-2.9.2
            c-blosc2-arvo-fuzz-with-asan-2.9.2))

(define (c-blosc2-fuzz-at-commit version commit checksum harness target)
  (let ((base (arvo-non-pie-static c-blosc2 #:name-suffix "")))
    (package
      (inherit base)
      (name "c-blosc2-arvo-fuzz")
      (version version)
      (source
       (arvo-git-origin "c-blosc2" version
                        "https://github.com/Blosc/c-blosc2.git"
                        commit checksum))
      (arguments
       (substitute-keyword-arguments (package-arguments base)
         ((#:configure-flags _ #~'())
          #~(list "-DBUILD_STATIC=ON" "-DBUILD_SHARED=OFF"
                  "-DBUILD_TESTS=OFF" "-DBUILD_FUZZERS=OFF"
                  "-DBUILD_BENCHMARKS=OFF" "-DBUILD_EXAMPLES=OFF"
                  "-DBUILD_PLUGINS=OFF"
                  "-DDEACTIVATE_AVX2=ON" "-DDEACTIVATE_AVX512=ON"
                  "-DPREFER_EXTERNAL_LZ4=ON" "-DPREFER_EXTERNAL_ZLIB=ON"
                  "-DPREFER_EXTERNAL_ZSTD=ON"
                  "-DCMAKE_POSITION_INDEPENDENT_CODE=OFF"
                  "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"))
         ((#:phases phases #~%standard-phases)
          #~(modify-phases #$phases
              (add-after 'unpack 'save-arvo-harness
                (lambda _
                  (setenv "ARVO_SOURCE_DIRECTORY" (getcwd))
                  (copy-file #$harness "arvo-harness.c")
                  (call-with-output-file "arvo_standalone_main.c"
                    (lambda (port)
                      (display #$%arvo-standalone-main-c port)))))
              (add-after 'install 'install-arvo-harness
                (lambda* (#:key outputs #:allow-other-keys)
                  (use-modules (srfi srfi-13))
                  (let* ((out (assoc-ref outputs "out"))
                         (source (getenv "ARVO_SOURCE_DIRECTORY"))
                         (binary (string-append out "/bin/" #$target)))
                    (mkdir-p (dirname binary))
                    (apply invoke #$(cc-for-target)
                           (append
                            (string-tokenize (getenv "CFLAGS"))
                            (list (string-append "-I" out "/include")
                                  (string-append source "/arvo-harness.c")
                                  (string-append source "/arvo_standalone_main.c")
                                  (car (find-files out "^libblosc2\\.a$"))
                                  "-llz4" "-lz" "-lzstd" "-lm" "-pthread"
                                  "-o" binary)
                            (string-tokenize (getenv "LDFLAGS"))))))))))))))

(define-public c-blosc2-arvo-fuzz-0-0.d9a951facac6
  (c-blosc2-fuzz-at-commit
   "0-0.d9a951facac6" "d9a951facac6e95b1a99a7f8ae569c9cff2fd4d4"
   "0aa8mf8mm6sqf2z3wrlmq80y7lbyss6fspz2i6g6dy59xyy7yxh6"
   "tests/fuzz/fuzz_compress.c" "compress_fuzzer"))

(define-public c-blosc2-arvo-fuzz-static-0-0.d9a951facac6
  (package
    (inherit c-blosc2-arvo-fuzz-0-0.d9a951facac6)
    (name "c-blosc2-arvo-fuzz-static")))

(define-public c-blosc2-arvo-fuzz-with-asan-0-0.d9a951facac6
  (arvo-with-asan c-blosc2-arvo-fuzz-0-0.d9a951facac6))

(define-public c-blosc2-arvo-fuzz-2.9.2
  (c-blosc2-fuzz-at-commit
   "2.9.2" "f344bb7c334ff025ea71e23d7a6742a9827745b9"
   "13rsl6cvdakw06mz9damc1rx4p9z5mc3jjwbpay1d83hnpnjwvqp"
   "tests/fuzz/fuzz_decompress_chunk.c" "decompress_chunk_fuzzer"))

(define-public c-blosc2-arvo-fuzz-static-2.9.2
  (package
    (inherit c-blosc2-arvo-fuzz-2.9.2)
    (name "c-blosc2-arvo-fuzz-static")))

(define-public c-blosc2-arvo-fuzz-with-asan-2.9.2
  (arvo-with-asan c-blosc2-arvo-fuzz-2.9.2))
