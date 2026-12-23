---
title: Package
description: "Reference for mongo in Blood: Io."
parent: Reference
nav_order: 10
---

<!-- Written by .github/scripts/api_docs.py. Change the comments in the code instead. -->

{% raw %}

# Package

<h2 id="io">Io</h2>

```rust
pub bundle Io = {
    std.sys.Net,
    std.sys.Dns,
    std.sys.Poll,
    std.sys.Clock,
    std.sys.Random,
    std.sys.TlsRoots,
    std.sys.Fs,
}
```

Everything a call to a server may use. Write `needs { mongo.Io }` on functions that make calls.

`std.sys.Host` provides all of it.

{% endraw %}
