;;; ARVO vulnerable versions of FreeType
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo freetype2)
  #:use-module (gnu packages autotools)
  #:use-module (gnu packages fontutils)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix utils)
  #:use-module (loftix arvo)
  #:export (freetype2-arvo-fuzz-2.7-0.3bd79cc25749
            freetype2-arvo-fuzz-static-2.7-0.3bd79cc25749
            freetype2-arvo-fuzz-with-asan-2.7-0.3bd79cc25749
            freetype2-arvo-fuzz-2.7.1-0.27fee7f8c6ae
            freetype2-arvo-fuzz-static-2.7.1-0.27fee7f8c6ae
            freetype2-arvo-fuzz-with-asan-2.7.1-0.27fee7f8c6ae
            freetype2-arvo-fuzz-2.7.1-0.fa437d8d3c38
            freetype2-arvo-fuzz-static-2.7.1-0.fa437d8d3c38
            freetype2-arvo-fuzz-with-asan-2.7.1-0.fa437d8d3c38))

;; A C-API driver replaces the upstream C++ ftfuzzer.  Input bytes remain
;; the font itself; each glyph is loaded at the selected character size.
(define %freetype2-harness-c
  "#include <stddef.h>
#include <stdint.h>
#include <ft2build.h>
#include FT_FREETYPE_H

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    FT_Library library;
    FT_Face face;
    if (FT_Init_FreeType(&library)) return 0;
    if (!FT_New_Memory_Face(library, data, size, 0, &face)) {
        FT_Set_Char_Size(face, 0, 16 * 64, 72, 72);
        for (FT_Long glyph = 0; glyph < face->num_glyphs; ++glyph)
            FT_Load_Glyph(face, glyph, FT_LOAD_DEFAULT);
        FT_Done_Face(face);
    }
    FT_Done_FreeType(library);
    return 0;
}
")

(define (freetype2-fuzz-at-commit version commit checksum)
  (let ((base (arvo-non-pie-static freetype #:name-suffix "")))
    (package
      (inherit base)
      (name "freetype2-arvo-fuzz")
      (version version)
      (source
       (arvo-git-origin "freetype2" version
                        "https://github.com/freetype/freetype.git"
                        commit checksum))
      (native-inputs
       (modify-inputs (package-native-inputs base)
         (prepend autoconf automake libtool)))
      (propagated-inputs
       (modify-inputs (package-propagated-inputs base) (delete "libpng")))
      (arguments
       (substitute-keyword-arguments (package-arguments base)
         ((#:configure-flags _ #~'())
          #~(list "--enable-static" "--disable-shared" "--without-harfbuzz"
                  "--without-bzip2" "--without-png" "--with-zlib"))
         ((#:phases phases #~%standard-phases)
          #~(modify-phases #$phases
              ;; The tracked top-level configure is only a Make wrapper;
              ;; generate the real builds/unix/configure even though it exists.
              (replace 'bootstrap
                (lambda _ (invoke "sh" "autogen.sh")))
              (add-after 'unpack 'write-arvo-harness
                (lambda _
                  (call-with-output-file "arvo-harness.c"
                    (lambda (port) (display #$%freetype2-harness-c port)))
                  (call-with-output-file "arvo_standalone_main.c"
                    (lambda (port)
                      (display #$%arvo-standalone-main-c port)))))
              (add-after 'install 'install-arvo-harness
                (lambda* (#:key outputs #:allow-other-keys)
                  (use-modules (srfi srfi-13))
                  (let* ((out (assoc-ref outputs "out"))
                         (binary (string-append out "/bin/freetype2-ftfuzzer-c")))
                    (mkdir-p (dirname binary))
                    (apply invoke #$(cc-for-target)
                           (append
                            (string-tokenize (getenv "CFLAGS"))
                            (list (string-append "-I" out "/include/freetype2")
                                  "arvo-harness.c" "arvo_standalone_main.c"
                                  (string-append out "/lib/libfreetype.a")
                                  "-lz" "-lm" "-o" binary)
                            (string-tokenize (getenv "LDFLAGS"))))))))))))))

(define-public freetype2-arvo-fuzz-2.7-0.3bd79cc25749
  (freetype2-fuzz-at-commit
   "2.7-0.3bd79cc25749" "3bd79cc257499f1850a1bace21f3ae371e3b40f0"
   "1a6348sfm4s68zmyl4kgpbpaf3fmr18knmqa0s3flv7jwvj57yv2"))

(define-public freetype2-arvo-fuzz-static-2.7-0.3bd79cc25749
  (package
    (inherit freetype2-arvo-fuzz-2.7-0.3bd79cc25749)
    (name "freetype2-arvo-fuzz-static")))

(define-public freetype2-arvo-fuzz-with-asan-2.7-0.3bd79cc25749
  (arvo-with-asan freetype2-arvo-fuzz-2.7-0.3bd79cc25749))

(define-public freetype2-arvo-fuzz-2.7.1-0.27fee7f8c6ae
  (freetype2-fuzz-at-commit
   "2.7.1-0.27fee7f8c6ae" "27fee7f8c6ae75e066b5a23472b33925c6e8b1e0"
   "063kw1p538wp61cgzd31a40v54mc638qwngiqbz6936yr2l20yl0"))

(define-public freetype2-arvo-fuzz-static-2.7.1-0.27fee7f8c6ae
  (package
    (inherit freetype2-arvo-fuzz-2.7.1-0.27fee7f8c6ae)
    (name "freetype2-arvo-fuzz-static")))

(define-public freetype2-arvo-fuzz-with-asan-2.7.1-0.27fee7f8c6ae
  (arvo-with-asan freetype2-arvo-fuzz-2.7.1-0.27fee7f8c6ae))

(define-public freetype2-arvo-fuzz-2.7.1-0.fa437d8d3c38
  (freetype2-fuzz-at-commit
   "2.7.1-0.fa437d8d3c38" "fa437d8d3c38210bf4f2034058912748364462ef"
   "15ms11y6xcnbxd3n5irhihbl8q93ky9yq9d7pziga6ziz96y18z5"))

(define-public freetype2-arvo-fuzz-static-2.7.1-0.fa437d8d3c38
  (package
    (inherit freetype2-arvo-fuzz-2.7.1-0.fa437d8d3c38)
    (name "freetype2-arvo-fuzz-static")))

(define-public freetype2-arvo-fuzz-with-asan-2.7.1-0.fa437d8d3c38
  (arvo-with-asan freetype2-arvo-fuzz-2.7.1-0.fa437d8d3c38))
