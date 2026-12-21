/*
 * Run one libFuzzer test input
 *
 * SPDX-FileCopyrightText: 2026 한승헌
 * SPDX-FileCopyrightText: 2026 Nguyễn Gia Phong
 * SPDX-License-Identifier: Apache-2.0
 */

#include <err.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#ifdef __cplusplus
extern "C" {
#endif
extern int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size);
#ifdef __cplusplus
}
#endif

int main(int argc, char **argv)
{
	if (argc != 2) {
		fprintf(stderr, "Usage: %s TEST_INPUT\n", argv[0]);
		return 1;
	}
	struct stat sb;
	if (stat(argv[1], &sb) == -1)
		err(EXIT_FAILURE, "stat");
	const size_t size = sb.st_size;
	const int fd = open(argv[1], O_RDONLY);
	if (fd == -1)
		err(EXIT_FAILURE, "open");
	uint8_t *data = (uint8_t *)mmap(NULL,
		size, PROT_READ, MAP_SHARED, fd, 0);
	if (data == MAP_FAILED)
		err(EXIT_FAILURE, "mmap");
	close(fd);
	const int status = LLVMFuzzerTestOneInput(data, size);
	munmap(data, size);
	return status;
}
