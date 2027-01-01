# MongoDB driver benchmarks

The same five operations run against a local MongoDB server using mongo.blood and the official Rust, Go, Node.js and Python drivers. [See the results](results/results.md) and [individual runs](results/run.json).

## Repeat the comparison

Use an idle machine on AC power with a native `mongod` on your path. You also need Blood 0.0.30, Cargo, Go, nvm with Node 24, pnpm and uv. The build selects Python 3.14 with uv. The runner uses Bash on macOS or Linux. From this directory, run

```sh
./run.sh --build --smoke
./run.sh
python3 report.py .build/run.json
```

Pass `--mongod /path/to/mongod` to select the server executable. The smoke test does one short pass to check all five clients. The second command replaces the smoke results with five full rounds. Use `--out FILE` for a different output path. Rebuild with `--build` after changing a client or the driver.

To refresh the README table, homepage charts and full report together, save the full run as `results/run.json` and run `python3 report.py results/run.json --site > results/results.md`. All three use the same median throughput.

The Blood release build uses this checkout and its lockfile in a temporary workspace. The build also compiles Rust in release mode and Go with its default optimizations.

The runner starts a standalone server on a free loopback port, checks its process ID and removes the temporary database when it exits. It uses unencrypted local TCP with no authentication, compression or retries. Each client runs alone with a fresh process and collections. Clients reuse one MongoDB client and issue **one operation at a time**. The first driver moves to the end after each round.

## What gets timed

The runner seeds 256 documents with integer IDs, a 1,024-byte ASCII string and a counter. Each driver uses its ordinary document API and decodes the returned documents. Point reads and updates cycle through all 256 IDs.

| Case | One operation |
|---|---|
| Ping | Run the MongoDB `ping` command. |
| Find | Read one document by its indexed `_id` and check the ID and payload length. |
| Insert | Insert one document with a new integer ID and a 1,024-byte string into a separate collection. Wait for acknowledgement. |
| Update | Increment one counter by one and check that exactly one document changed. |
| Scan | Read all 256 documents in ID order, in batches of 64. Check every ID and payload length. |

After each client the runner reads back every inserted document and checks every counter, including warm-up writes. A failed check stops the run.

Each client times the call and its checks with a monotonic clock. The first 2,000 calls per case warm up the connection, runtime and server cache. The next 10,000 count. Scans use 100 warm-ups and 500 measured calls. Throughput is the measured count divided by the sum of call durations. Setup, printing timings and the independent read-back checks are outside the timed calls.

The report shows the median of the five throughputs and the median of the five per-run latency percentiles. The range shows how much throughput moved between rounds. Multiply scans per second by 256 for documents per second.

These figures include local network and server time. They measure a single stream of operations on a small hot dataset. They cannot tell you how a connection pool scales, how much CPU the driver alone uses, or what to expect with TLS, replication or a remote database.
