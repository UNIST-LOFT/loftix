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

;; Registered ARVO CVEs in the exact format expected by (guix scripts expose).
;; Append project entries here as Phase 4 completes each CVE.
(define %arvo-buggy-packages
  '())
