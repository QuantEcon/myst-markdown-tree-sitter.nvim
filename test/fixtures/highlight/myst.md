# MyST highlighting fixture

The snapshot test (test/integration/highlight_snapshot_spec.lua) records how
every line below is highlighted. Plain *markdown* with **bold**, `code` and a
[link](https://example.org).

- a list item
- [ ] a task

> A block quote.

## Code cells, one per documented alias

```{code-cell} python
import numpy as np
x = np.sum([1, 2])  # total
```

```{code-cell} python3
def f(n):
    return n + 1
```

```{code-cell} ipython
print(f"{x}")
```

```{code-cell} ipython3
for i in range(3):
    pass
```

```{code-cell} javascript
const xs = [1, 2].map((x) => x * 2);
```

```{code-cell} js
function f(a) { return a; }
```

```{code-cell} typescript
let n: number = 1;
```

```{code-cell} ts
interface P { name: string }
```

```{code-cell} bash
echo "$HOME" | wc -c
```

```{code-cell} sh
if [ -f x ]; then exit 0; fi
```

```{code-cell} r
x <- c(1, 2, 3)
```

```{code-cell} julia
f(x) = x^2 + 1
```

```{code-cell} c
int main(void) { return 0; }
```

```{code-cell} cpp
std::vector<int> v{1, 2};
```

```{code-cell} rust
fn main() { let x: u8 = 1; }
```

```{code-cell} go
func main() { fmt.Println("hi") }
```

## Option lines

```{code-cell} python
:tags: [hide-input]
y = 2
```

```{code-cell} python
---
tags: [remove-output]
---
z = 3
```

## Other code directives

```{code-block} python
import os
```

```{code} javascript
let a = 1;
```

```{sourcecode} bash
ls -la
```

## Math

```{math}
\int_0^1 f(x)\,dx
```

$$
E = mc^2
$$

```latex
\frac{a}{b}
```

```{math}
:label: concise-label
\sqrt{\pi}
```

```{math}
---
label: system
nowrap: true
---
$$
\begin{aligned}
  y &= a x + b \\
  \mathbf{A} &= \begin{bmatrix} 1 & 0 \\ 0 & 1 \end{bmatrix}
\end{aligned}
$$
```

## Not code

```{note}
An admonition is not injected.
```

```{code-cell}
no language given
```

```python
print("a plain fenced block")
```
