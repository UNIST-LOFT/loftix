;;; ARVO vulnerable versions of curl
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo curl)
  #:use-module (gnu packages autotools)
  #:use-module (gnu packages compression)
  #:use-module (gnu packages curl)
  #:use-module (gnu packages perl)
  #:use-module (gnu packages pkg-config)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module (loftix arvo)
  #:export (curl-arvo-fuzz-7.56.1-0.e240a546a7ac
            curl-arvo-fuzz-static-7.56.1-0.e240a546a7ac
            curl-arvo-fuzz-with-asan-7.56.1-0.e240a546a7ac
            curl-arvo-fuzz-7.58.0
            curl-arvo-fuzz-static-7.58.0
            curl-arvo-fuzz-with-asan-7.58.0
            curl-arvo-fuzz-7.59.0-0.7750b14be12a
            curl-arvo-fuzz-static-7.59.0-0.7750b14be12a
            curl-arvo-fuzz-with-asan-7.59.0-0.7750b14be12a))

;; These exact curl-fuzzer revisions come from each ARVO image's source
;; inventory.  The three .cc translation units use only C curl/POSIX APIs
;; and a hand-written six-byte TLV reader, not C++ classes or a TLV framework.
;; Their only C++ syntax is the extern "C" entry-point declaration/definition;
;; removing that linkage annotation produces the same harness in plain C.
;; TEST_CMD for all targets is "@@".
(define (curl-fuzz-at-ref ref version checksum
                          harness-ref harness-checksum protocol target)
  (let ((harness
         (arvo-git-origin "curl-fuzzer" harness-ref
                          "https://github.com/curl/curl-fuzzer.git"
                          harness-ref harness-checksum)))
    (package
      (inherit curl)
      (name "curl-arvo-fuzz")
      (version version)
      (source
       (arvo-git-origin "curl" version "https://github.com/curl/curl.git"
                        ref checksum))
      (outputs '("out"))
      (native-inputs (list autoconf automake libtool perl pkg-config))
      (inputs (list zlib))
      (native-search-paths '())
      (arguments
       (list
        #:tests? #f
        #:strip-binaries? #f
        #:configure-flags
        #~'("--disable-shared" "--enable-static"
            "--without-ssl" "--without-gnutls"
            "--without-libidn2" "--without-libpsl"
            "--without-libssh2" "--without-nghttp2"
            "--disable-ldap" "--disable-ldaps" "--disable-werror")
        #:phases
        (with-imported-modules '((loftix transform))
          #~(begin
              (use-modules (srfi srfi-13))
              (modify-phases %standard-phases
                (replace 'bootstrap
                  (lambda _
                    (invoke "autoreconf" "--install" "--symlink" "-I" "m4")))
                ;; Old configure probes still define main with implicit int.
                (add-before 'configure 'set-arvo-flags
                  #$(arvo-env-phase
                     #:cflags (string-append %arvo-cflags
                                             " -Wno-error=implicit-int")))
                (replace 'build
                  (lambda* (#:key parallel-build? #:allow-other-keys)
                    (invoke "make" "-C" "lib"
                            "-j" (if parallel-build?
                                     (number->string (parallel-job-count)) "1"))
                    (for-each
                     (lambda (file)
                       (copy-file (string-append #$harness "/" file) file))
                     '("curl_fuzzer.h" "testinput.h"))
                    (for-each
                     (lambda (stem)
                       (copy-file (string-append #$harness "/" stem ".cc")
                                  (string-append stem ".c")))
                     '("curl_fuzzer" "curl_fuzzer_tlv" "curl_fuzzer_callback"))
                    (substitute* '("curl_fuzzer.c" "testinput.h")
                      (("extern \"C\" ") ""))
                    (call-with-output-file "arvo_standalone_main.c"
                      (lambda (port)
                        (display #$%arvo-standalone-main-c port)))
                    (apply invoke #$(cc-for-target)
                           (append
                            (string-tokenize (getenv "CFLAGS"))
                            (string-tokenize (getenv "LDFLAGS"))
                            (list "-Iinclude"
                                  #$(string-append "-DFUZZ_PROTOCOLS_" protocol)
                                  "curl_fuzzer.c" "curl_fuzzer_tlv.c"
                                  "curl_fuzzer_callback.c"
                                  "arvo_standalone_main.c"
                                  "lib/.libs/libcurl.a" "-lz"
                                  "-o" #$target)))))
                (replace 'install
                  (lambda _
                    (install-file #$target
                                  (string-append #$output "/bin"))))))))))))

(define-public curl-arvo-fuzz-7.56.1-0.e240a546a7ac
  (curl-fuzz-at-ref
   "e240a546a7ac2fa7956adb664b8c40c4dee4f82b" "7.56.1-0.e240a546a7ac"
   "108kgd9bswqri75nc2k7blry9isq4jy0yhf7rsnfz2f1qd1gr8dg"
   "ee2c65bcd4db3385d054e3f80473b5fd1740d4a6"
   "0lhrb42vpsaldrxygc6zy45kgjx6sys3qdh6r4l10kj76ybs52py"
   "FTP" "curl_fuzzer_ftp"))

(define-public curl-arvo-fuzz-static-7.56.1-0.e240a546a7ac
  (package
    (inherit curl-arvo-fuzz-7.56.1-0.e240a546a7ac)
    (name "curl-arvo-fuzz-static")))

(define-public curl-arvo-fuzz-with-asan-7.56.1-0.e240a546a7ac
  (arvo-with-asan curl-arvo-fuzz-7.56.1-0.e240a546a7ac))

(define-public curl-arvo-fuzz-7.58.0
  (curl-fuzz-at-ref
   "curl-7_58_0" "7.58.0"
   "1fb2ff9nhs8yigw5rcnpyv19g9dsn0cn37nw6v1wp9f6clzx5ilx"
   "be3b11f58f60421f52e07bca80ccdab471ba1adb"
   "1jfl9lccph3d5kdsnll31qgrvmis98i2y0s3mxs32s6r5qp0giyj"
   "RTSP" "curl_fuzzer_rtsp"))

(define-public curl-arvo-fuzz-static-7.58.0
  (package
    (inherit curl-arvo-fuzz-7.58.0)
    (name "curl-arvo-fuzz-static")))

(define-public curl-arvo-fuzz-with-asan-7.58.0
  (arvo-with-asan curl-arvo-fuzz-7.58.0))

(define-public curl-arvo-fuzz-7.59.0-0.7750b14be12a
  (curl-fuzz-at-ref
   "7750b14be12a60ec3a8ed0c471f210703d94128f" "7.59.0-0.7750b14be12a"
   "11h879ybfbsmqqk9xffvxzh03h1kfvklz8g8wcy0hcxy9wq1440i"
   "56ce9da814a2d50d74173db524f73e7574ddf640"
   "19kb5ibn1bdq4ddccxksl7zslijbca9vh6asirsghhnvj7j1v0x7"
   "RTSP" "curl_fuzzer_rtsp"))

(define-public curl-arvo-fuzz-static-7.59.0-0.7750b14be12a
  (package
    (inherit curl-arvo-fuzz-7.59.0-0.7750b14be12a)
    (name "curl-arvo-fuzz-static")))

(define-public curl-arvo-fuzz-with-asan-7.59.0-0.7750b14be12a
  (arvo-with-asan curl-arvo-fuzz-7.59.0-0.7750b14be12a))
