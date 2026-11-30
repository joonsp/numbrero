# Numbrero Bar Plugin (`io.github.joonsp.numbrero`)

![Numbrero](preview.png)

A lightweight Omarchy shell bar widget and split-gutter quick-calc popup with a built-in pure-JS evaluator, pairing seamlessly with the native [Numbrero](https://github.com/joonsp/numbrero) desktop app.

- **Side-by-side live results gutter:** evaluates variables, math functions, currencies (`$`, `€`, `£`, `¥`, `kr`), percentages (`20% of 150`, `20% off $150`), base conversions (`255 in hex`), and unit conversions (`5 km in mi`, `72 F in C`) in real time beside every line, plus live variable chips below.
- **Click to copy:** click any result row or variable chip to copy its value, or click **Copy All** to copy the entire worksheet with inline `// result` comments.
- **Configurable precision:** click `.6` in the footer to cycle decimal places (`2`, `4`, `6`, `8`).
- **Open App / Get Full App:** launches the full multi-sheet desktop app if `numbrero` is installed, or opens <https://github.com/joonsp/numbrero> if not.

## Dependencies

- `wl-copy` (`wl-clipboard`) for click-to-copy
- Optional: `numbrero` binary on `PATH` from <https://github.com/joonsp/numbrero>

No sudo or pkexec is required.

## Installation

```bash
omarchy plugin add https://github.com/joonsp/omarchy-numbrero.git --enable
```

## Removal

```bash
omarchy plugin disable io.github.joonsp.numbrero
omarchy plugin remove io.github.joonsp.numbrero
```

## License

[MIT License](LICENSE)
