;;; Packages for software systhesis
;;;
;;; SPDX-FileCopyrightText: 2024-2026 Nguyễn Gia Phong
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix synthesis)
  #:use-module (gnu packages)
  #:use-module (gnu packages base)
  #:use-module (gnu packages debug)
  #:use-module (gnu packages instrumentation)
  #:use-module (gnu packages java)
  #:use-module (gnu packages machine-learning)
  #:use-module (gnu packages maths)
  #:use-module (gnu packages parallel)
  #:use-module (gnu packages patchutils)
  #:use-module (gnu packages python)
  #:use-module (gnu packages python-build)
  #:use-module (gnu packages python-check)
  #:use-module (gnu packages python-xyz)
  #:use-module (gnu packages valgrind)
  #:use-module (gnu packages zig)
  #:use-module (guix build-system gnu)
  #:use-module (guix build-system pyproject)
  #:use-module (guix download)
  #:use-module (guix fossil-download)
  #:use-module (guix gexp)
  #:use-module (guix git-download)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (guix packages)
  #:use-module (loftix fuzzing)
  #:use-module (loftix model-checking))

(define-public python-pacfix
  (package
    (name "python-pacfix")
    (version "0.0.3")
    (source
      (origin
        (method url-fetch)
        (uri (pypi-uri "pacfix" version))
        (sha256
          (base32 "1gpr410gfwab5mg3k57r001mddqgxk9d5rbn89v1wczi51ljlsc5"))))
    (build-system pyproject-build-system)
    (native-inputs (list python-flit-core))
    (propagated-inputs (list python-pysmt))
    (arguments '(#:phases
                 (modify-phases %standard-phases
                   (replace 'check
                     (lambda* (#:key tests? #:allow-other-keys)
                       (when tests?
                         (invoke "python" "-m" "unittest" "-v")))))))
    (home-page "https://github.com/hsh814/pacfix-python")
    (synopsis "PAC-learning-based program systhesizer")
    (description "Pacfix systhesizes predicate expressions for program repair
from values in possitive and negative examples using a PAC learning algorithm.")
    (license license:expat)))

(define-public syminfer
  (let ((commit "7e1ebec4899d7687607e4fdd4c284dd835d68eec")
        (revision "0"))
    (package
      (name "syminfer")
      (version (git-version "2.0.2b" revision commit))
      (source
       (origin
         (method git-fetch)
         (uri (git-reference
               (url "https://github.com/dynaroars/dig")
               (commit commit)))
         (file-name (git-file-name name version))
         (sha256
          (base32 "090bzr2303wybdkqdsndn5i264k15pw89fmixb5rg5zx350mrsmf"))
         (patches (search-patches "patches/syminfer-pyproject.patch"))
         (modules '((guix build utils)))
         (snippet #~(with-directory-excursion "src"
                      (delete-file-recursively "algebraicaxioms")
                      (delete-file-recursively "beta")
                      (delete-file-recursively "prover")
                      (delete-file "java/asm-all-5.2.jar")
                      (delete-file "kip.py")
                      (delete-file "preconds.py")
                      (delete-file "tmp.py")))))
      (build-system pyproject-build-system)
      (arguments
       (list #:phases
             #~(modify-phases %standard-phases
                 (add-after 'unpack 'set-paths
                   (lambda* (#:key inputs outputs #:allow-other-keys)
                     (substitute* (find-files "src" "\\.py$")
                       (("beartype\\.") "")
                       ((".*beartype.*") ""))
                     (substitute* "src/settings.py"
                       (("^(SRC_DIR) = .*" all lhs)
                        (simple-format #f "~a = Path(~s)\n"
                          lhs (site-packages inputs outputs)))
                       (("^(JAVAC_CMD) = .*" all lhs)
                        (simple-format #f "~a = Path(~s)\n"
                          lhs (search-input-file inputs "bin/javac")))
                       (("^(JAVA_CMD) = .*" all lhs)
                        (simple-format #f "~a = Path(~s)\n"
                          lhs (search-input-file inputs "bin/java")))
                       (("^(    ASM_JAR) = .*" all lhs)
                        (simple-format #f "~a = Path(~s)\n"
                          lhs (search-input-file
                               inputs
                               "lib/m2/org/ow2/asm/asm/6.0/asm-6.0.jar")))
                       (("^(    CIVL_RUN) = .*" all lhs)
                        (simple-format #f "~a = '~a verify ~a ~a'.format\n"
                          lhs
                          (search-input-file inputs "bin/civl")
                          "-maxdepth={maxdepth}"
                          "{file}"))))))
             #:tests?
             #f))                       ;no test
      (native-inputs (list python-setuptools))
      (inputs (list civl
                    java-asm
                    (list openjdk "jdk")
                    python-pycparser
                    python-sympy
                    z3))
      (home-page "https://github.com/dynaroars/dig")
      (synopsis "Numerical invariant generation tool")
      (description
       "SymInfer is an invariant generation tool that discovers
program properties at arbitrary program locations (e.g., loop invariants,
post conditions).  It infers program invariants or properties
over program execution traces or program source code.  SymInfer supports
many forms of numerical invariants, including nonlinear equalities,
octagonal and interval properties, min/max-plus relations,
and congruence relations.")
      (license license:expat))))

(define-public taosc
  (package
    (name "taosc")
    (version "0.3.0-alpha.13")
    (source
     (origin
       (method fossil-fetch)
       (uri (fossil-reference
             (uri "https://chim.loan/taosc")
             (check-in version)))
       (sha256
        (base32 "1jzxd7yvq4invjx85bjsd97422vxkyh2nqlxpayjv3y3vrfq29bs"))))
    (build-system gnu-build-system)
    (arguments
     (list
      #:imported-modules
      (cons '(guix build zig-utils)
            %default-gnu-imported-modules)
      #:modules
      (cons '(guix build zig-utils)
            %default-gnu-modules)
      #:make-flags
      #~(cons (string-append "PREFIX=" #$output)
              (map (lambda (pair)
                     (simple-format #f "~a=~a"
                       (car pair)
                       (search-input-file
                        %build-inputs (in-vicinity "bin" (cdr pair)))))
                   '(("E9COMPILE" . "e9compile") ("E9TOOL" . "e9tool")
                     ("FIND" . "find")
                     ("FUZZOLIC" . "fuzzolic")
                     ("PARALLEL" . "parallel")
                     ("QEMUAFL" . "afl-qemu-trace")
                     ("VALGRIND" . "valgrind"))))
      #:phases
      #~(modify-phases %standard-phases
          (replace 'configure zig-configure))))
    (native-inputs (list zig-0.16))
    (inputs
     (list (package
             (inherit aflplusplus)
             (name "aflplusplus")
             (version "5.03c")
             (source
              (origin
                (method git-fetch)
                (uri (git-reference
                      (url "https://github.com/AFLplusplus/AFLplusplus")
                      (commit (string-append "v" version))))
                (file-name (git-file-name name version))
                (sha256
                 (base32
                  "13536ml58k42gl0jsiyzhr0ny8j16xqyqihcsglm77kph7ziy3li"))))
             (inputs
              (modify-inputs inputs
               (replace
                "qemu"
                (let ((revision "4")
                      (commit "15ca888f23c652b977149080bd8d83668f3d04e4")
                      (checksum
                       "1786fy5jif78qz2wamddl4yfigmc0r1a719s5d2q1nxwkbwfqk1v"))
                  (package
                    (inherit (lookup-package-input aflplusplus "qemu"))
                    (name "qemu")
                    (version (git-version "5.2.50" revision commit))
                    (source
                     (origin
                       (method git-fetch)
                       (uri (git-reference
                             (url "https://github.com/AFLplusplus/qemuafl")
                             (commit commit)
                             (recursive? #t)))
                       (file-name (git-file-name name version))
                       (sha256 (base32 checksum))))))))))
           dyninst
           e9patch
           fann
           findutils
           fuzzolic
           parallel
           valgrind))
    (synopsis "Emergency binary patcher")
    (description "Taosc generates emergent fixes for binaries.")
    (home-page "https://chim.loan/taosc")
    (license license:agpl3+)))
