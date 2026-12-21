;;; Logging packages
;;;
;;; SPDX-FileCopyrightText: 2026 Nguyễn Gia Phong
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix logging)
  #:use-module (gnu packages check)
  #:use-module (gnu packages python-build)
  #:use-module (guix build-system cmake)
  #:use-module (guix build-system pyproject)
  #:use-module (guix gexp)
  #:use-module (guix git-download)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (guix packages))

(define-public c-sbsv
  (package
    (name "c-sbsv")
    (version "0.3.4")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/hsh814/sbsv")
             (commit (string-append "v" version))))
       (file-name (git-file-name name version))
       (sha256
        (base32 "1yasf6j7n2nbnns7xb4lznny7vw8w953klc7991dm8lamk1mhi44"))
       (modules '((guix build utils)))
       (snippet #~(begin                ;remove the separate Python library
                    (delete-file-recursively "sbsv")
                    (delete-file-recursively "tests")
                    (delete-file "MANIFEST.in")
                    (delete-file "pyproject.toml")
                    (delete-file "setup.cfg")
                    (delete-file "setup.py")
                    (delete-file "uv.lock")))))
    (build-system cmake-build-system)
    (arguments
     (list #:phases
           #~(modify-phases %standard-phases
               (add-after 'unpack 'change-directory
                 (lambda _ (chdir "libsbsv")))
               (add-after 'change-directory 'prefer-dynamic-build
                 (lambda _
                   (substitute* "CMakeLists.txt"
                     (("\\<STATIC\\>") "SHARED")))))))
    (home-page "https://github.com/hsh814/sbsv")
    (synopsis "Square bracket separated values")
    (description
     "This C library provides a schema-driven structured log data format
for the ease of writing and parsing.")
    (license license:expat)))

(define-public python-sbsv
  (package
    (name "python-sbsv")
    (version "0.3.4")
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/hsh814/sbsv")
             (commit (string-append "v" version))))
       (file-name (git-file-name name version))
       (sha256
        (base32 "1yasf6j7n2nbnns7xb4lznny7vw8w953klc7991dm8lamk1mhi44"))
       (modules '((guix build utils)))
       (snippet
        #~(begin                        ;unbundle c-sbsv
            (delete-all-but "libsbsv/src" "sbsv_internal.h")
            (delete-all-but "libsbsv" "src")
            (substitute* "setup.py"
              ((" *\"libsbsv/src/.*") "")
              (("\"libsbsv/include\", ") "")
              (("( *)include_dirs=.*" include-dirs indent)
               (string-append include-dirs indent "libraries=['sbsv'],"))
              ((" *optional=True,.*") ""))))))
    (build-system pyproject-build-system)
    (arguments
     (list #:phases #~(modify-phases %standard-phases
                        (add-after 'unpack 'remove-setuptools-legacy
                          (lambda _
                            (substitute* "pyproject.toml"
                              ((":__legacy__") "")))))))
    (native-inputs (list python-setuptools python-pytest))
    (inputs (list c-sbsv))
    (home-page "https://github.com/hsh814/sbsv")
    (synopsis "Square bracket separated values")
    (description
     "This Python package provides a schema-driven structured log data format
for the ease of writing and parsing.")
    (license license:expat)))
