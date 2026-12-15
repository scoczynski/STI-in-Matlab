**English** | [Português](README.pt-BR.md)

# STI – IEC 60268-16:2020 for MATLAB

A MATLAB application and function library that calculates the **Speech Transmission Index (Full STI)** from a measured **impulse response** (indirect method). It follows **IEC 60268-16:2020**. Measured octave-band levels of **signal + noise** and **background noise** are added by post-processing, as the standard prescribes.

- Graphical interface in **Portuguese or English**
- **No toolboxes required**
- Reads `.ita` files (ITA-Toolbox format) even without the ITA-Toolbox installed, plus `.wav` and `.flac`
- Checks the standard's requirements automatically and reports each one as met ✓, not met ✗, caution ⚠ or information •
- Exports results to Excel and plots to PNG

![STI_App in English: MTF of a synthetic impulse response with measured levels](docs/screenshot_en.png)

---

## Contents

- [Requirements](#requirements)
- [Installation](#installation)
- [Quick start: graphical interface](#quick-start-graphical-interface)
- [Command-line use](#command-line-use)
- [Method and compliance with IEC 60268-16:2020](#method-and-compliance-with-iec-60268-162020)
- [Validation](#validation)
- [What the user must still check](#what-the-user-must-still-check)
- [Limitations](#limitations)
- [Files](#files)
- [Authors](#authors)
- [How to cite](#how-to-cite)
- [License](#license)
- [Acknowledgements](#acknowledgements)

---

## Requirements

- **MATLAB R2020a or newer.** It has been tested on R2025b.
- **No toolbox is needed.** The octave filters are designed in the code itself.
- **ITA-Toolbox (optional).** If it is on the path, `.ita` files are read with `ita_read`. Otherwise, they are read directly as MAT-files.
- **Sampling rate of at least 44.1 kHz recommended.** The 8 kHz octave band reaches 11.3 kHz, so the sampling rate must be above 22.6 kHz.

## Installation

```bash
git clone https://github.com/<user>/<repository>.git
```

In MATLAB, add the folder to the path, or work from inside it:

```matlab
addpath('path/to/repository')
```

## Quick start: graphical interface

```matlab
STI_App                     % opens the interface (last language used)
STI_App([], 'en')           % opens in English
STI_App('room.ita', 'en')   % opens with an impulse response already loaded
```

1. **Load IR…** accepts `.ita`, `.wav,` and `.flac`. Choose the channel if the file has more than one.
2. **Analysis window.** The default is 0-3 s. The plot shows the window and the direct sound.
3. **Measured octave-band levels** (125 Hz to 8 kHz, Leq, dB SPL) go in two columns: **Signal + noise** and **Background noise**. You can type them, paste them from Excel (decimal commas accepted), or import a `.xlsx`, `.csv`, or `.txt` file. If the table is left empty, the STI of the impulse response alone is calculated, with no noise and no auditory effects (A.4.1).
4. **Calculate STI.**

**Results.** The app shows:
- the STI and its qualification band (Annex F)
- the MTF of every band, as a plot and as a table
- the MTI per band
- a table per band, and the 14 × 7 MTF matrix
- the list of standard checks

**History and export.**
- Every calculation is added to the **History** tab, which can be exported to Excel.
- **Export result…** writes a `.xlsx` workbook with six sheets: Summary, Bands, MTF_final, MTF_IR_only, TI and Checks.
- **Save plots…** writes the plots as PNG files.

**Language.** Pick **Português** or **English** in the menu next to **Calculate STI**. The whole interface switches at once, including the checks of a result already on screen. The choice is remembered the next time the app opens.

### Import file format for levels

Seven rows (125 Hz to 8 kHz) by two columns: signal + noise, then background noise. A first column with the band frequencies is optional.

```text
125	60.0	45.0
250	62.0	44.0
...
8000	40.0	25.0
```

### Automation

`fig = STI_App(...)` returns the figure. `fig.UserData` holds functions that drive the interface without dialogs, for example in scripts or tests:

```matlab
fig = STI_App([], 'en');
api = fig.UserData;
api.carregar('room.ita');                       % load the IR
api.definirJanela(0, 3);                        % analysis window (s)
api.definirNiveis(SN, N);                       % 1x7 levels (dB SPL)
api.calcular();                                 % calculate (raises errors instead of dialogs)
R = api.resultado();                            % result struct
api.exportar('result.xlsx');                    % Excel workbook
api.exportarHistorico('history.xlsx');
api.definirIdioma('pt');                        % switch language
```

## Command-line use

```matlab
% STI of the impulse response only (room/channel, no noise, no auditory effects)
STI = sti_iec60268_16('room.wav');

% With measured octave-band levels, 125 Hz ... 8 kHz, Leq in dB SPL
SN = [60 62 63 58 52 46 40];   % signal + noise (test signal on)
N  = [45 44 42 38 33 28 25];   % background noise (test signal off)
[STI, R] = sti_iec60268_16('room.ita', SN, N, 'sinalIncluiRuido', true, 'idioma', 'en');
```

With `'verbose'` set to true (the default), the function prints a table per band and the list of checks.

**Input formats.** The first argument can be:
- a `.ita`, `.wav` or `.flac` file
- an `itaAudio` object
- a struct with fields `h` (samples) and `fs` (Hz)
- a 14 × 7 MTF matrix that is already free of noise and auditory effects

### Options (name/value pairs)

| Option | Default | Description |
|---|---|---|
| `'canal'` | `1` | Channel of the impulse response |
| `'janela'` | `[]` | `[t_start t_end]` in s from the start of the file. `[]` means `[0 duracao]`. |
| `'duracao'` | `3` | Length of the default window (s) |
| `'sinalIncluiRuido'` | `false` | `true` means `Ls` is the signal + noise reading. The signal is then obtained by exact energetic subtraction, $I_s = I_{S+N} - I_N$. |
| `'efeitosAuditivos'` | `true` | Auditory masking (A.4.2) and reception threshold (A.4.3). Use only with levels in dB SPL. |
| `'compensarRuidoRI'` | `false` | Removes the measurement noise contained in the impulse response from the MTF (Annex M, step 4). |
| `'filtragem'` | `'reversa'` | `'reversa'` is the backward filtering the standard requires (A.3.2.2). `'fasezero'` is a non-normative alternative. |
| `'ordemFiltro'` | `8` | Order of the Butterworth prototype |
| `'correcaoMaxima'` | `Inf` | Non-normative cap on the noise correction (dB). With a finite value, the STI becomes an upper bound. |
| `'grafico'` | `false` | Plots the MTF and the MTI |
| `'verbose'` | `true` | Prints the table and the checks |
| `'idioma'` | `'pt'` | `'pt'` or `'en'`: language of the checks, errors, printout and plot |

### Main output fields (`R`)

| Field | Content |
|---|---|
| `STI`, `classe` | STI and qualification band (Annex F) |
| `STIsemRuido` | STI of the impulse response alone |
| `MTI`, `TI`, `SNReff` | Modulation transfer indices and intermediate values |
| `m0`, `mFinal` | MTF of the impulse response (14 × 7), and the final MTF with noise and auditory effects |
| `Ls`, `Ln`, `SNR`, `correcaoK` | Signal level after subtraction, noise level, S/N and correction applied, per band |
| `Ltotal`, `La`, `fatorRuido`, `fatorAuditivo` | Total level, masking level and correction factors |
| `verificacoes` | Standard checks in the chosen language (`verificacoesIdiomas.pt` / `.en` holds both) |
| `diagnosticoRI` | Window, pre-delay before the direct sound, IR SNR per band, T20, filter attenuation |

### Batch processing

`calculo_STI_IEC60268_16.m` processes several measurement points at once and prints the spatial mean. Edit the `medicoes` cell array with one row per point:

```matlab
medicoes = {'P1.ita', SN1, N1;
            'P2.ita', SN2, N2};
```

## Method and compliance with IEC 60268-16:2020

| Clause | Implementation |
|---|---|
| 6.1 | MTF from the impulse response by the Schroeder equation, $m(f_m) = \left\lvert \int h^2(t)\, e^{-j 2\pi f_m t}\, dt \right\rvert \,/ \int h^2(t)\, dt$, with 14 modulation frequencies from 0.63 to 12.5 Hz. |
| 6.2 b | Analysed duration ≥ 1.6 s and ≥ T/2. T is estimated as T20 per band. Checked automatically. |
| 6.2 c | Impulse response SNR ≥ 20 dB in every band. Checked automatically. |
| A.3.2.2 | Octave filters from 125 Hz to 8 kHz, Butterworth, −3 dB at the band edges, ≥ 42 dB attenuation at the centre frequency of each adjacent band, **backward filtering**. Checked automatically. |
| A.2.3 | Ambient noise: $m' = m \cdot I_s / (I_s + I_n)$. With signal + noise readings, $I_s = I_{S+N} - I_N$ exactly. A band with S+N ≤ N gets $I_s = 0$ and is flagged ✗. |
| A.4.2 | Level-dependent auditory masking from the **total** level of band k−1 (Table A.2) |
| A.4.3 | Absolute speech reception threshold (Table A.3). The standard prints $A_k/E$; it is read as $A_k/10$. |
| A.2.4 | $m'' = m' \cdot I / (I + I_{am} + I_{rt})$, then m is truncated to ≤ 1 |
| A.2.1, A.2.2 | $SNR_{eff} = 10\lg\left(m/(1-m)\right)$ clipped to ±15 dB, $TI = (SNR_{eff}+15)/30$, MTI as the mean over the 14 $f_m$, and $STI = \sum \alpha_k MTI_k - \sum \beta_k \sqrt{MTI_k\, MTI_{k+1}}$ with the male weights of Table A.1 |
| Annex F | Qualification bands U, J, I, H, G, F, E, D, C, B, A, A+ |

**Why the window starts at t = 0.** With backward filtering, the band-filtered energy of the direct sound appears *before* the direct sound. The impulse response is therefore analyzed as acquired, from t = 0. The app checks that at least about 60 ms precede the direct sound, the time in which the 125 Hz filter response accumulates 99 % of its energy. If the window starts at the direct sound instead, band energy is lost and the STI is underestimated.

## Validation

Run `validacao_sti_iec60268_16`. With the default backward filtering, all tests pass:

| Test | Result |
|---|---|
| Worked example of Table M.2 (Annex M) | STI = 0.509. Intermediate steps agree within 1e-5. |
| Synthetic impulse responses of C.3.3, RT from 0.125 to 8 s | Maximum \|Δm\| = 0.002 (limit 0.05). ΔSTI < 0.001 (limit 0.01). |
| Octave filters (A.3.2.2, C.4.1) at fs = 44.1 kHz | Adjacent-band attenuation ≥ 47.8 dB (limit 42 dB). The in-house design matches `butter` + `sosfilt` within 5e-13 (when the Signal Processing Toolbox is available). |
| Energetic noise subtraction | Error 2e-14 dB. Bands with S+N ≤ N are flagged correctly. |
| Comparison with `ita_speech_transmission_index` (optional; needs the ITA-Toolbox and a local measurement) | Difference of 0.0014 on a measured classroom impulse response. The ITA filters have 32.6 dB adjacent-band attenuation and are zero-phase. |

Test 3 compares the filters using `butter` and `sosfilt` only when the Signal Processing Toolbox is installed; otherwise, it skips that comparison. Test 5 runs only when the ITA-Toolbox and the local measurement file are found. The application itself needs neither.

## What the user must still check

- **Distortion products (6.3).** With swept-sine measurements, look at the impulse response plot. Make sure no harmonic distortion products fall inside the analysis window, and move the window end if they do.
- **Levels.** Enter octave-band Leq values in dB SPL: signal + noise with the test signal on, and background noise with it off. The speech level must be the one appropriate to the application being assessed.
- **Interpretation of ⚠.** When (S+N) − N is below 3 dB, the noise subtraction becomes very sensitive to level measurement errors.

## Limitations

- Only the **indirect method (Full STI from an impulse response)** is implemented. STIPA and the direct method with modulated test signals are not.
- Only **male speech** is supported. The 2020 edition removed the female spectrum and weights.
- This software has not been verified as an STI measuring instrument in the sense of Annex C. The validation above uses the standard's worked example and synthetic test signals.
- The **IEC 60268-16 standard is not included** in this repository; it is copyrighted. Obtain it from IEC or from your national standards body.

## Files

| File | Purpose |
|---|---|
| `STI_App.m` | Graphical interface (Portuguese/English) |
| `sti_iec60268_16.m` | Calculation engine: MTF, post-processing, STI and checks |
| `ler_resposta_impulso.m` | Reads `.ita`, `.wav`, `.flac`, `.aif` and `.ogg` impulse responses |
| `calculo_STI_IEC60268_16.m` | Script for one or many measurement points |
| `validacao_sti_iec60268_16.m` | Validation tests (Table M.2, C.3.3, filters, noise subtraction) |

The code identifiers and comments are in Portuguese. The interface, the checks, and the error messages are available in both languages.

The screenshots in `docs/` were generated using a synthetic impulse response (T = 0.9 s) and illustrative levels, not from real measurement data.

## Authors

- Rodrigo Scoczynski Ribeiro
- Giulia Fratoni
- Virginia Tardini

## How to cite

If you use this software in academic work, please cite it as:

> Ribeiro, R. S., Fratoni, G., & Tardini, V. (2026). *STI – IEC 60268-16:2020 for MATLAB* [Computer software]. https://github.com/&lt;user&gt;/&lt;repository&gt;

## License

Copyright (C) 2026 Rodrigo Scoczynski Ribeiro, Giulia Fratoni, Virginia Tardini

This program is free software, distributed under the terms of the **GNU General Public License, version 3 (GPL-3.0)**. It comes WITHOUT ANY WARRANTY. See [LICENSE](LICENSE) for the full text.

## Acknowledgements

The implementation was checked against `ita_speech_transmission_index` from the [ITA-Toolbox](https://www.ita-toolbox.org) (RWTH Aachen University). The `.ita` reader follows the file format written by the ITA-Toolbox.
