/*
 * MAP2RLE.c - Game Boy level map RLE compressor (CMD version)
 *
 * Row-major raw .MAP (1 byte/tile) -> .RLE for HBJones.
 * C port of MAP2RLE.py with the same command line and output format.
 *
 * Format (decoder: see RLE_Unpack in HBJONES.ASM):
 *   Stream of tokens, no end marker. Decoder stops after W*H bytes.
 *   Control byte C:
 *     C < $80 : literal run, copy next (C+1) bytes verbatim (1..128)
 *     C >= $80: repeat run, repeat next 1 byte (C-$80+3) times (3..130)
 *   Data bytes are tile IDs ($00-$FF, your maps use $00-$07).
 *
 * Build:
 *   gcc -O2 -o MAP2RLE.exe MAP2RLE.c
 *
 * Usage:
 *   MAP2RLE LEVEL11.MAP LEVEL11.RLE --width 140 --height 18
 *   MAP2RLE --check LEVEL11.MAP LEVEL11.RLE --width 140 --height 18
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void usage(const char *prog)
{
    fprintf(stderr,
            "usage: %s [-h] [--check] --width WIDTH --height HEIGHT src dst\n"
            "\n"
            "Game Boy level map RLE compressor.\n"
            "\n"
            "positional arguments:\n"
            "  src            input .MAP raw file\n"
            "  dst            output .RLE file\n"
            "\n"
            "options:\n"
            "  -h, --help     show this help message and exit\n"
            "  --width WIDTH  map width in tiles (required)\n"
            "  --height HEIGHT\n"
            "                 map height in tiles (required)\n"
            "  --check        verify roundtrip after encoding\n",
            prog);
}

static unsigned char *read_file(const char *path, size_t *size_out)
{
    FILE *f = fopen(path, "rb");
    unsigned char *buf;
    long size;
    size_t got;

    if (!f) {
        fprintf(stderr, "ERROR: cannot open '%s' for reading\n", path);
        return NULL;
    }
    if (fseek(f, 0, SEEK_END) != 0 || (size = ftell(f)) < 0 ||
        fseek(f, 0, SEEK_SET) != 0) {
        fprintf(stderr, "ERROR: cannot determine size of '%s'\n", path);
        fclose(f);
        return NULL;
    }

    buf = (unsigned char *)malloc((size_t)size + 1);
    if (!buf) {
        fprintf(stderr, "ERROR: out of memory reading '%s'\n", path);
        fclose(f);
        return NULL;
    }

    got = fread(buf, 1, (size_t)size, f);
    fclose(f);
    if (got != (size_t)size) {
        fprintf(stderr, "ERROR: short read on '%s'\n", path);
        free(buf);
        return NULL;
    }

    *size_out = (size_t)size;
    return buf;
}

static int write_file(const char *path, const unsigned char *data, size_t size)
{
    FILE *f = fopen(path, "wb");
    size_t put;

    if (!f) {
        fprintf(stderr, "ERROR: cannot open '%s' for writing\n", path);
        return 0;
    }
    put = fwrite(data, 1, size, f);
    if (fclose(f) != 0 || put != size) {
        fprintf(stderr, "ERROR: write failed on '%s'\n", path);
        return 0;
    }
    return 1;
}

/* Longest possible output: every literal run costs 1 control byte per 128
 * data bytes, plus the repeat runs are always smaller than their input. */
static unsigned char *encode(const unsigned char *data, size_t n, size_t *out_len)
{
    unsigned char *out = (unsigned char *)malloc(n + n / 128 + 2);
    size_t out_pos = 0;
    size_t i = 0;

    if (!out) {
        fprintf(stderr, "ERROR: out of memory while encoding\n");
        return NULL;
    }

    while (i < n) {
        size_t run = 1;

        /* Look for repeat run starting at i (min length 3 to be worth it) */
        while (i + run < n && data[i + run] == data[i] && run < 130)
            run++;

        if (run >= 3) {
            out[out_pos++] = (unsigned char)(0x80 + (run - 3));
            out[out_pos++] = data[i];
            i += run;
        } else {
            /* Literal run: collect until a 3+ repeat starts or 128 bytes */
            size_t ctrl_pos = out_pos++;
            size_t lit = 0;

            while (i < n && lit < 128) {
                size_t run2 = 1;

                /* peek repeat length at i */
                while (i + run2 < n && data[i + run2] == data[i] && run2 < 130)
                    run2++;

                if (run2 >= 3)
                    break; /* let next iteration emit it as repeat */

                out[out_pos++] = data[i];
                lit++;
                i++;
            }

            out[ctrl_pos] = (unsigned char)(lit - 1); /* 0..127 = 1..128 */
        }
    }

    *out_len = out_pos;
    return out;
}

static unsigned char *decode(const unsigned char *stream, size_t stream_len,
                             size_t out_len, size_t *decoded_len)
{
    unsigned char *out = (unsigned char *)malloc(out_len ? out_len : 1);
    size_t pos = 0;
    size_t i = 0;

    if (!out) {
        fprintf(stderr, "ERROR: out of memory while decoding\n");
        return NULL;
    }

    while (pos < out_len) {
        unsigned char c;
        size_t cnt;

        if (i >= stream_len) {
            fprintf(stderr, "ERROR: truncated stream\n");
            free(out);
            return NULL;
        }
        c = stream[i++];

        if (c < 0x80) {
            cnt = (size_t)c + 1;
            if (i + cnt > stream_len || pos + cnt > out_len) {
                fprintf(stderr, "ERROR: literal run overruns stream\n");
                free(out);
                return NULL;
            }
            memcpy(out + pos, stream + i, cnt);
            i += cnt;
            pos += cnt;
        } else {
            size_t k;

            cnt = (size_t)(c - 0x80) + 3;
            if (i >= stream_len || pos + cnt > out_len) {
                fprintf(stderr, "ERROR: repeat run overruns stream\n");
                free(out);
                return NULL;
            }
            for (k = 0; k < cnt; k++)
                out[pos++] = stream[i];
            i++;
        }
    }

    *decoded_len = pos;
    return out;
}

int main(int argc, char **argv)
{
    const char *src = NULL;
    const char *dst = NULL;
    long width = -1;
    long height = -1;
    int check = 0;
    int i;
    int positional = 0;

    unsigned char *raw = NULL;
    unsigned char *rle = NULL;
    size_t raw_len = 0;
    size_t rle_len = 0;
    size_t expect;
    int rc = 1;

    for (i = 1; i < argc; i++) {
        const char *arg = argv[i];

        if (strcmp(arg, "-h") == 0 || strcmp(arg, "--help") == 0) {
            usage(argv[0]);
            return 0;
        } else if (strcmp(arg, "--check") == 0) {
            check = 1;
        } else if (strcmp(arg, "--width") == 0 || strcmp(arg, "--height") == 0) {
            long value;
            char *end = NULL;

            if (i + 1 >= argc) {
                fprintf(stderr, "ERROR: %s requires a value\n", arg);
                return 2;
            }
            value = strtol(argv[++i], &end, 10);
            if (!end || *end != '\0' || value <= 0) {
                fprintf(stderr, "ERROR: invalid value for %s: '%s'\n", arg, argv[i]);
                return 2;
            }
            if (arg[2] == 'w')
                width = value;
            else
                height = value;
        } else if (strncmp(arg, "--width=", 8) == 0 ||
                   strncmp(arg, "--height=", 9) == 0) {
            const char *value_str = strchr(arg, '=') + 1;
            char *end = NULL;
            long value = strtol(value_str, &end, 10);

            if (!end || *end != '\0' || value <= 0) {
                fprintf(stderr, "ERROR: invalid value in '%s'\n", arg);
                return 2;
            }
            if (arg[2] == 'w')
                width = value;
            else
                height = value;
        } else if (arg[0] == '-' && arg[1] != '\0') {
            fprintf(stderr, "ERROR: unknown option '%s'\n", arg);
            usage(argv[0]);
            return 2;
        } else {
            if (positional == 0)
                src = arg;
            else if (positional == 1)
                dst = arg;
            else {
                fprintf(stderr, "ERROR: unexpected argument '%s'\n", arg);
                return 2;
            }
            positional++;
        }
    }

    if (!src || !dst || width <= 0 || height <= 0) {
        if (positional < 2)
            fprintf(stderr, "ERROR: src and dst are required\n");
        if (width <= 0 || height <= 0)
            fprintf(stderr, "ERROR: --width and --height are required\n");
        usage(argv[0]);
        return 2;
    }

    raw = read_file(src, &raw_len);
    if (!raw)
        goto done;

    expect = (size_t)width * (size_t)height;
    if (raw_len != expect)
        fprintf(stderr,
                "WARNING: %s is %lu bytes, expected %ldx%ld=%lu. "
                "Continuing anyway.\n",
                src, (unsigned long)raw_len, width, height,
                (unsigned long)expect);

    rle = encode(raw, raw_len, &rle_len);
    if (!rle)
        goto done;

    if (!write_file(dst, rle, rle_len))
        goto done;

    (void)check; /* roundtrip is always verified, like the Python tool */

    printf("%s (%luB) -> %s (%luB) %.1f%%  W=%ld H=%ld\n",
           src, (unsigned long)raw_len, dst, (unsigned long)rle_len,
           raw_len ? 100.0 * (double)rle_len / (double)raw_len : 0.0,
           width, height);
    printf("12 levels like this ~= %luB ROM (~%.1fK)\n",
           (unsigned long)(rle_len * 12), (double)(rle_len * 12) / 1024.0);

    {
        size_t back_len = 0;
        unsigned char *back = decode(rle, rle_len, raw_len, &back_len);

        if (!back)
            goto done;
        if (back_len != raw_len || memcmp(back, raw, raw_len) != 0) {
            fprintf(stderr, "ROUNDTRIP FAILED\n");
            free(back);
            goto done;
        }
        free(back);
        printf("roundtrip OK\n");
    }

    rc = 0;

done:
    free(raw);
    free(rle);
    return rc;
}
