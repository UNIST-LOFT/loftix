;;; ARVO vulnerable versions of Leptonica
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo leptonica)
  #:use-module (gnu packages image)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module (loftix arvo)
  #:export (leptonica-arvo-fuzz-1.79.0-0.26425b91ea85
            leptonica-arvo-fuzz-static-1.79.0-0.26425b91ea85
            leptonica-arvo-fuzz-with-asan-1.79.0-0.26425b91ea85
            leptonica-arvo-fuzz-1.79.0-0.56315e1081ef
            leptonica-arvo-fuzz-static-1.79.0-0.56315e1081ef
            leptonica-arvo-fuzz-with-asan-1.79.0-0.56315e1081ef
            leptonica-arvo-fuzz-1.79.0-0.695ff35cab05
            leptonica-arvo-fuzz-static-1.79.0-0.695ff35cab05
            leptonica-arvo-fuzz-with-asan-1.79.0-0.695ff35cab05))

(define (leptonica-fuzz-at-commit version commit checksum target)
  (let ((base (arvo-non-pie-static leptonica #:name-suffix "")))
    (package
      (inherit base)
      (name "leptonica-arvo-fuzz")
      (version version)
      (source
       (arvo-git-origin "leptonica" version
                        "https://github.com/DanBloomberg/leptonica.git"
                        commit checksum))
      (native-inputs
       (modify-inputs (package-native-inputs base) (delete "gnuplot")))
      (inputs
       (modify-inputs (package-inputs base) (delete "giflib" "libwebp")))
      (arguments
       (substitute-keyword-arguments (package-arguments base)
         ((#:configure-flags _ #~'())
          #~(list "--enable-static" "--disable-shared" "--disable-programs"
                  "--without-libwebp" "--without-libwebpmux"
                  "--without-giflib"))
         ((#:phases phases #~%standard-phases)
          #~(modify-phases #$phases
              (delete 'provide-absolute-giflib-reference)
              (add-after 'unpack 'port-arvo-harness-to-c
                (lambda _
                  ;; These wrappers use only the C API, not FuzzedDataProvider.
                  ;; Keep their API calls and input decoding unchanged.
                  (copy-file (string-append "prog/fuzzing/" #$target ".cc")
                             "prog/fuzzing/arvo-harness.c")
                  (substitute* "prog/fuzzing/arvo-harness.c"
                    (("extern \"C\" ") "")
                    (("#include <cmath>") "#include <math.h>")
                    (("#include <cstddef>") "#include <stddef.h>")
                    (("#include <cstdint>") "#include <stdint.h>")
                    (("#include <cstdlib>") "#include <stdlib.h>")
                    (("#include <cstring>") "#include <string.h>")
                    (("static const bool DebugOutput = false;")
                     "static const int DebugOutput = 0;")
                    (("namespace \\{") "")
                    (("\\}  // namespace") "")
                    (("^int16_t ReadInt16") "static int16_t ReadInt16")
                    (("reinterpret_cast<const unsigned char\\*>\\(data\\)")
                     "data")
                    (("Pix\\*") "PIX *")
                    (("nullptr") "NULL")
                    (("constexpr float") "const float"))
                  (call-with-output-file "arvo_standalone_main.c"
                    (lambda (port)
                      (display #$%arvo-standalone-main-c port)))))
              (add-after 'install 'install-arvo-harness
                (lambda* (#:key outputs #:allow-other-keys)
                  (use-modules (ice-9 popen) (ice-9 textual-ports)
                               (srfi srfi-1) (srfi srfi-13))
                  (let* ((out (assoc-ref outputs "out"))
                         (binary (string-append out "/bin/" #$target)))
                    (setenv "PKG_CONFIG_PATH"
                            (string-append out "/lib/pkgconfig:"
                                           (getenv "PKG_CONFIG_PATH")))
                    (let* ((pipe (open-pipe* OPEN_READ "pkg-config"
                                             "--libs" "--static" "lept"))
                           (libs (string-tokenize (get-string-all pipe))))
                      (unless (zero? (close-pipe pipe))
                        (error "Cannot resolve Leptonica link dependencies"))
                      (mkdir-p (dirname binary))
                      (apply invoke #$(cc-for-target)
                             (append
                              (string-tokenize (getenv "CFLAGS"))
                              (list "-include" "stdint.h"
                                    (string-append "-I" out "/include/leptonica")
                                    "prog/fuzzing/arvo-harness.c"
                                    "arvo_standalone_main.c"
                                    (car (find-files out "^liblept(onica)?\\.a$")))
                              (filter (lambda (lib)
                                        (not (member lib '("-llept" "-lleptonica"))))
                                      libs)
                              (string-tokenize (getenv "LDFLAGS"))
                              (list "-lm" "-o" binary))))))))))))))

(define-public leptonica-arvo-fuzz-1.79.0-0.26425b91ea85
  (leptonica-fuzz-at-commit
   "1.79.0-0.26425b91ea85" "26425b91ea850552d11af0ead0557eb0a328785f"
   "11d56rgzy7bjsi1kf8milrq8c8cvs0v3kfp7bvm5j5n5gnp2clvj"
   "pix_rotate_shear_fuzzer"))

(define-public leptonica-arvo-fuzz-static-1.79.0-0.26425b91ea85
  (package
    (inherit leptonica-arvo-fuzz-1.79.0-0.26425b91ea85)
    (name "leptonica-arvo-fuzz-static")))

(define-public leptonica-arvo-fuzz-with-asan-1.79.0-0.26425b91ea85
  (arvo-with-asan leptonica-arvo-fuzz-1.79.0-0.26425b91ea85))

(define-public leptonica-arvo-fuzz-1.79.0-0.56315e1081ef
  (leptonica-fuzz-at-commit
   "1.79.0-0.56315e1081ef" "56315e1081efde6e14b88840d53876816fb2a7ca"
   "1iin6fg79yi0d54j34bwv3rb0kafgwb25vw18qxqwpfg7wj7lsd1"
   "ccbord_fuzzer"))

(define-public leptonica-arvo-fuzz-static-1.79.0-0.56315e1081ef
  (package
    (inherit leptonica-arvo-fuzz-1.79.0-0.56315e1081ef)
    (name "leptonica-arvo-fuzz-static")))

(define-public leptonica-arvo-fuzz-with-asan-1.79.0-0.56315e1081ef
  (arvo-with-asan leptonica-arvo-fuzz-1.79.0-0.56315e1081ef))

(define-public leptonica-arvo-fuzz-1.79.0-0.695ff35cab05
  (leptonica-fuzz-at-commit
   "1.79.0-0.695ff35cab05" "695ff35cab05b6e7f80da48118a2b8fbe76d74e3"
   "0f1w523x7mdhcj2nd8nayhw1jhm3qibrkgg4j331rsjdpnxzyx2x"
   "colorquant_fuzzer"))

(define-public leptonica-arvo-fuzz-static-1.79.0-0.695ff35cab05
  (package
    (inherit leptonica-arvo-fuzz-1.79.0-0.695ff35cab05)
    (name "leptonica-arvo-fuzz-static")))

(define-public leptonica-arvo-fuzz-with-asan-1.79.0-0.695ff35cab05
  (arvo-with-asan leptonica-arvo-fuzz-1.79.0-0.695ff35cab05))
