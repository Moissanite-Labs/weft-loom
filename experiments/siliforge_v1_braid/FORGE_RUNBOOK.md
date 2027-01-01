# Convert local weights

Use this guide to select a memory plan and turn local matrix files into a checked weight store. The converter runs on the host. It accepts a canonical tensor layout and never fetches a checkpoint.

## Select the budget

The [inventory table](results/footprints.csv) maps each row to its checkpoint family and manifest. Each device has columns for 4,096, 16,384 and 65,536 tokens, in that order. Figures are GiB rounded to three decimals. Admission uses unrounded bytes.

| Row | Discrete 4k | 16k | 64k | Unified 4k | 16k | 64k |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 4.671 | 5.445 | 7.196 | 4.671 | 5.445 | 8.545 |
| 2 | 7.193 | 7.199 | 7.178 | 17.778 | 18.033 | 19.054 |
| 3 | 3.106 | 3.301 | 4.080 | 3.106 | 3.301 | 4.080 |
| 4 | 4.565 | 4.663 | 5.055 | 4.565 | 4.663 | 5.055 |
| 5 | 4.247 | 4.394 | 4.980 | 4.247 | 4.394 | 4.980 |
| 6 | 4.192 | 4.580 | 6.133 | 4.192 | 4.580 | 6.133 |
| 7 | 2.156 | 2.496 | 3.855 | 2.156 | 2.496 | 3.855 |

The discrete limit is 7,730,941,132 bytes, the whole bytes in 7.2 GiB. The unified limit is 55,834,574,848 bytes, or 52 GiB. Each total includes weight codes, scales, metadata, the key and value cache and temporary buffers for one stream. The converter itself needs separate host memory and output space.

Row 2 keeps 62, 60 and 49 of 128 experts per layer on the discrete device. It takes the largest prefix that fits a uniform three bit trial and then solves for rates. A longer context can lower total device use by moving more experts to the host. The unified plan keeps them all.

At the longest context, row 2 needs 11,108,879,360 host bytes, including staging. If every active expert misses, transfers reach 1,124,272,128 bytes per token across the device link. Both ends reserve double buffers. Check the actual link rate and expert hit rate before relying on this layout.

## Prepare the input

Use the small hybrid example first. The output directory must be new. The example generates synthetic arrays, converts them, reads every matrix back and prints a digest.

```sh
./forge demo ../example
```

1. Choose a file in [the manifest directory](results/manifests/) and set `PLAN` to its path. Set `LENGTH` to an exact token count from the table. Set `SOURCE` to the directory of exported arrays and `OUTPUT` to a new directory under an existing parent.

2. Print the expected names, shapes, locations and sizes. Compare them with the checkpoint revision, including embeddings, shared weights, expert order and cache ownership.

```sh
./forge inventory "$PLAN" "$LENGTH"
```

3. Export one file named `<name>.npy` per entry. Keep dots in each name. Use row-major little-endian floating arrays of 16 or 32 bits. A matrix maps its columns to its rows. Store a vector as one row. Concatenate query, key and value rows in that order. Put gate rows before expansion rows and export the tied embedding once.

4. Preserve logical expert identifiers. Export each discrete state transition as its diagonal after discretisation. Row 4 alternates three state layers with one attention layer. Row 6 has a feedforward width of 14,336. Revise the layout and regenerate the plans if any real dimension or operation differs.

5. For calibration, place optional files with the same names in a `calibration` subdirectory. Supply 1 to 4,096 input rows per compressed matrix, with matching column counts. Keep evaluation prompts separate. Without samples the converter compares squared weight errors and skips the test on calibration winners.

## Convert and verify

The conversion command validates all three plans in the selected file, checks the source inventory, packs the requested context and verifies the output before making the directory visible.

```sh
./forge convert "$PLAN" "$LENGTH" "$SOURCE" "$OUTPUT"
```

Keep the printed digest independently as `SEAL`. Recheck it before mounting the store.

```sh
./forge verify "$PLAN" "$LENGTH" "$OUTPUT" "$SEAL"
```

| File | Contents |
|---|---|
| `device.bin` | Resident matrices in inventory order |
| `host.bin` | Cold expert matrices, empty for a fully resident plan |
| `index.bin` | One 64 byte record per matrix, including its location, offset, length, shape, rate and digest |
| `report.json` | Host audit record with source digests, measured kurtosis, codebooks, calibration choices and stability bounds |

Each packed matrix stores a 64 byte header, 256 bytes for dictionaries, one signed exponent per input column and a 16 bit scale word per 64 weights. Each group adds eight times its bit rate in code bytes. Protected routers, norms and transition diagonals use four bytes per value. The report stays outside the device allocation.

EquiQuant balances input and weight peaks with powers of two. With samples, Demolition also passes the first group's error into its neighbour using a regularised covariance solve. This is a local Schur correction on pairs of 64 columns. Anti-Flip accepts a change only when squared projection error falls and every previously correct calibration winner stays correct.

A discrete diagonal must have maximum absolute value below one. For a full transition the library instead checks the largest absolute row sum. This sufficient bound can reject a stable matrix. The check covers the exported transition. It cannot establish stability of an entire nonlinear sequence.

## Check a live integration

Use `Store.linear` to compare each packed projection with local floating results. The [runtime adapter](src/python/runtime.py) loads a shared readout and the selected specialist by logical identifier. It also accepts a frozen prefix for attention. The paired clock accepts two phases of signed integer scores. Match the recurrence and check the router before using that clock.

The cache plan stores the last 128 tokens at full width per owner. It shares earlier rows across pairs of visits at half width and charges both projection maps and extrema for blocks of 32. Verify that the checkpoint permits these groups. Recompute the budget when a head, window, modality or visit needs a separate cache.

Before deployment, measure peak allocation, transfer volume, first token latency and steady decode time. Compare decisions and held out quality with the same checkpoint, prompts and visible tokens. Keep exact replay available. Reject any unexplained route change, unstable transition, memory excess or wrong certified answer. A checkpoint exporter and device kernels remain integration work.
