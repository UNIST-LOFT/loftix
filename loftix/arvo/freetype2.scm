;;; ARVO vulnerable versions of FreeType
;;;
;;; SPDX-FileCopyrightText: 2026 UNIST Lab of Software
;;; SPDX-License-Identifier: GPL-3.0-or-later

(define-module (loftix arvo freetype2)
  #:use-module (gnu packages autotools)
  #:use-module (gnu packages backup)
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

;; Faithful pure-C port of upstream src/tools/ftfuzzer/ftfuzzer.cc
;; (per docs/work/plans/freetype2_strategies.json).
;; Preserves: libarchive tar-or-raw framing, FT_Attach_Stream attachments,
;; face/named-instance enumeration, deterministic Algorithm S bitmap size
;; sampling (2.7.1+), FT_Get_MM_Var / FT_Set_Var_Design_Coordinates, and
;; FT_Load_Glyph without introducing libstdc++.
(define %freetype2-harness-c
  "#include <archive.h>
#include <archive_entry.h>

#include <assert.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include <ft2build.h>
#include FT_FREETYPE_H
#include FT_GLYPH_H
#include FT_CACHE_H
#include FT_CACHE_CHARMAP_H
#include FT_CACHE_IMAGE_H
#include FT_CACHE_SMALL_BITMAPS_H
#include FT_SYNTHESIS_H
#include FT_ADVANCES_H
#include FT_OUTLINE_H
#include FT_BBOX_H
#include FT_MODULE_H
#include FT_CFF_DRIVER_H
#include FT_TRUETYPE_DRIVER_H
#include FT_MULTIPLE_MASTERS_H

typedef struct {
    FT_Byte *data;
    size_t size;
    size_t cap;
    int owned;
} ByteBuf;

typedef struct {
    ByteBuf *items;
    size_t count;
    size_t cap;
} FileList;

typedef struct {
    int n;
    int N;
    int t;
    int m;
    uint32_t r;
} ArvoRandom;

static void arvo_random_init(ArvoRandom *rng, int n, int N) {
    rng->n = n;
    rng->N = N;
    rng->t = 0;
    rng->m = 0;
    rng->r = 12345;
}

static int arvo_random_get(ArvoRandom *rng) {
    if (rng->m >= rng->n)
        return -1;
    for (;;) {
        rng->r ^= rng->r << 13;
        rng->r ^= rng->r >> 17;
        rng->r ^= rng->r << 5;
        double u = (double)rng->r / (double)UINT32_MAX;
        if ((rng->N - rng->t) * u >= (rng->n - rng->m)) {
            rng->t++;
            continue;
        }
        rng->t++;
        rng->m++;
        return rng->t;
    }
}

static int bytebuf_append(ByteBuf *buf, const FT_Byte *src, size_t n) {
    if (n == 0)
        return 0;
    if (buf->size + n > buf->cap) {
        size_t next = buf->cap ? buf->cap * 2 : 256;
        while (next < buf->size + n) {
            if (next > SIZE_MAX / 2)
                return -1;
            next *= 2;
        }
        FT_Byte *grown = (FT_Byte *)realloc(buf->data, next);
        if (!grown)
            return -1;
        buf->data = grown;
        buf->cap = next;
    }
    memcpy(buf->data + buf->size, src, n);
    buf->size += n;
    return 0;
}

static int filelist_push(FileList *list, ByteBuf entry) {
    if (list->count == list->cap) {
        size_t next = list->cap ? list->cap * 2 : 4;
        ByteBuf *grown = (ByteBuf *)realloc(list->items, next * sizeof(ByteBuf));
        if (!grown)
            return -1;
        list->items = grown;
        list->cap = next;
    }
    list->items[list->count++] = entry;
    return 0;
}

static void filelist_free(FileList *list) {
    for (size_t i = 0; i < list->count; i++) {
        if (list->items[i].owned)
            free(list->items[i].data);
    }
    free(list->items);
    list->items = NULL;
    list->count = 0;
    list->cap = 0;
}

static int archive_read_entry_data(struct archive *ar, ByteBuf *vw) {
    for (;;) {
        const void *buff = NULL;
        size_t size = 0;
        la_int64_t offset = 0;
        int r = archive_read_data_block(ar, &buff, &size, &offset);
        if (r == ARCHIVE_EOF)
            return ARCHIVE_OK;
        if (r != ARCHIVE_OK)
            return r;
        if (bytebuf_append(vw, (const FT_Byte *)buff, size) != 0)
            return ARCHIVE_FATAL;
    }
}

static void parse_data(const uint8_t *data, size_t size, FileList *files) {
    struct archive *a = archive_read_new();
    if (a) {
        archive_read_support_format_tar(a);
        if (archive_read_open_memory(a, (void *)data, size) == ARCHIVE_OK) {
            for (;;) {
                struct archive_entry *entry = NULL;
                int r = archive_read_next_header(a, &entry);
                if (r != ARCHIVE_OK)
                    break;
                ByteBuf entry_data = { NULL, 0, 0, 1 };
                r = archive_read_entry_data(a, &entry_data);
                if (r != ARCHIVE_OK) {
                    free(entry_data.data);
                    break;
                }
                if (filelist_push(files, entry_data) != 0) {
                    free(entry_data.data);
                    break;
                }
            }
            archive_read_close(a);
        }
        archive_read_free(a);
    }
    if (files->count == 0) {
        ByteBuf raw = { (FT_Byte *)data, size, size, 0 };
        (void)filelist_push(files, raw);
    }
}

static void setIntermediateAxis(FT_Face face) {
    if (!FT_HAS_MULTIPLE_MASTERS(face))
        return;
    FT_MM_Var *variations = NULL;
    if (FT_Get_MM_Var(face, &variations))
        return;
    FT_Fixed *coords = NULL;
    if (variations->num_axis > 0) {
        coords = (FT_Fixed *)calloc(variations->num_axis, sizeof(FT_Fixed));
        if (!coords) {
            free(variations);
            return;
        }
        for (unsigned int i = 0; i < variations->num_axis; i++) {
            coords[i] = (variations->axis[i].minimum +
                         variations->axis[i].def) / 2;
        }
    }
    (void)FT_Set_Var_Design_Coordinates(face, variations->num_axis, coords);
    free(coords);
    free(variations);
}

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size_) {
    FT_Library library = NULL;
    int init_result = FT_Init_FreeType(&library);
    assert(!init_result);

#ifdef ARVO_SET_CFF_HINTING_ADOBE
    {
        unsigned int cff_hinting_engine = FT_CFF_HINTING_ADOBE;
        FT_Property_Set(library, \"cff\", \"hinting-engine\", &cff_hinting_engine);
    }
#endif

    if (size_ < 1) {
        FT_Done_FreeType(library);
        return 0;
    }

    FileList files = { NULL, 0, 0 };
    parse_data(data, size_, &files);
    if (files.count == 0) {
        FT_Done_FreeType(library);
        return 0;
    }

    FT_Face face = NULL;
    FT_Int32 load_flags = FT_LOAD_DEFAULT;

    if (FT_New_Memory_Face(library,
                           files.items[0].data,
                           (FT_Long)files.items[0].size,
                           -1,
                           &face)) {
        filelist_free(&files);
        FT_Done_FreeType(library);
        return 0;
    }
    long num_faces = face->num_faces;
    FT_Done_Face(face);

    for (long face_index = 0; face_index < num_faces; face_index++) {
        if (FT_New_Memory_Face(library,
                               files.items[0].data,
                               (FT_Long)files.items[0].size,
                               -(face_index + 1),
                               &face))
            continue;
        long num_instances = face->style_flags >> 16;
        FT_Done_Face(face);

        for (long instance_index = 0;
             instance_index < num_instances + 1;
             instance_index++) {
            if (FT_New_Memory_Face(library,
                                   files.items[0].data,
                                   (FT_Long)files.items[0].size,
                                   (instance_index << 16) + face_index,
                                   &face))
                continue;

            for (size_t files_index = 1;
                 files_index < files.count;
                 files_index++) {
                FT_Open_Args open_args;
                memset(&open_args, 0, sizeof(open_args));
                open_args.flags = FT_OPEN_MEMORY;
                open_args.memory_base = files.items[files_index].data;
                open_args.memory_size = (FT_Long)files.items[files_index].size;
                FT_Attach_Stream(face, &open_args);
            }

#ifdef ARVO_RANDOM_BITMAP_SIZES
            int max_idx = face->num_fixed_sizes < 10
                            ? face->num_fixed_sizes
                            : 10;
            ArvoRandom pool;
            arvo_random_init(&pool, max_idx, face->num_fixed_sizes);
#else
            int max_idx = face->num_fixed_sizes;
#endif

            for (int idx = 0; idx <= max_idx; idx++) {
                FT_Int32 flags = load_flags;
                if (!idx) {
                    if (FT_Set_Char_Size(face, 20 * 64, 20 * 64, 72, 72))
                        continue;
                    flags |= FT_LOAD_NO_BITMAP;
                } else {
                    if (instance_index)
                        continue;
#ifdef ARVO_RANDOM_BITMAP_SIZES
                    if (FT_Select_Size(face, arvo_random_get(&pool) - 1))
                        continue;
#else
                    if (FT_Select_Size(face, idx - 1))
                        continue;
#endif
                    flags |= FT_LOAD_COLOR;
                }

                if (instance_index == 0)
                    setIntermediateAxis(face);

                for (unsigned int glyph_index = 0;
                     glyph_index < (unsigned int)face->num_glyphs;
                     glyph_index++) {
                    if (FT_Load_Glyph(face, glyph_index, flags))
                        continue;
                }
            }
            FT_Done_Face(face);
        }
    }

    filelist_free(&files);
    FT_Done_FreeType(library);
    return 0;
}
")

(define* (freetype2-fuzz-at-commit version commit checksum
                                   #:key (extra-defines '()))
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
      (inputs
       (modify-inputs (package-inputs base)
         (prepend libarchive)))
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
                            '#$extra-defines
                            (list (string-append "-I" out "/include/freetype2")
                                  "arvo-harness.c" "arvo_standalone_main.c"
                                  (string-append out "/lib/libfreetype.a")
                                  "-larchive" "-lz" "-lm" "-o" binary)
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
   "063kw1p538wp61cgzd31a40v54mc638qwngiqbz6936yr2l20yl0"
   #:extra-defines '("-DARVO_SET_CFF_HINTING_ADOBE"
                     "-DARVO_RANDOM_BITMAP_SIZES")))

(define-public freetype2-arvo-fuzz-static-2.7.1-0.27fee7f8c6ae
  (package
    (inherit freetype2-arvo-fuzz-2.7.1-0.27fee7f8c6ae)
    (name "freetype2-arvo-fuzz-static")))

(define-public freetype2-arvo-fuzz-with-asan-2.7.1-0.27fee7f8c6ae
  (arvo-with-asan freetype2-arvo-fuzz-2.7.1-0.27fee7f8c6ae))

(define-public freetype2-arvo-fuzz-2.7.1-0.fa437d8d3c38
  (freetype2-fuzz-at-commit
   "2.7.1-0.fa437d8d3c38" "fa437d8d3c38210bf4f2034058912748364462ef"
   "15ms11y6xcnbxd3n5irhihbl8q93ky9yq9d7pziga6ziz96y18z5"
   #:extra-defines '("-DARVO_SET_CFF_HINTING_ADOBE"
                     "-DARVO_RANDOM_BITMAP_SIZES")))

(define-public freetype2-arvo-fuzz-static-2.7.1-0.fa437d8d3c38
  (package
    (inherit freetype2-arvo-fuzz-2.7.1-0.fa437d8d3c38)
    (name "freetype2-arvo-fuzz-static")))

(define-public freetype2-arvo-fuzz-with-asan-2.7.1-0.fa437d8d3c38
  (arvo-with-asan freetype2-arvo-fuzz-2.7.1-0.fa437d8d3c38))
