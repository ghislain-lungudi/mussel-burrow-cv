# Freshwater mussel burrowing in a hydraulic flume

The MATLAB tracker follows the top of the mussel shell in side-view frames. The sediment bed profile provides a reference for estimating burrowing depth. A second program uses changes in depth over time to identify burrowing and resurfacing.

## Check the results without downloading the frames

Download this repository as a ZIP and extract it. In MATLAB, open the **code** folder and run

```matlab
setup_validation()
```

On the first run, this extracts the measurements from `data/validation.zip` next to the MATLAB programs. It then checks the position errors, depth differences and event timing against the archived results. To repeat the checks or regenerate the validation tables and plots, run

```matlab
results = check_mussel_results();
results = run_validation();
```

The second command writes to `code/Reanalysis`. A later run may replace those outputs. Both commands use the archived measurements. They do not run the tracker again.

| Validation interval | Frames with paired positions | Position RMSE | Depth RMSE |
|---|---:|---:|---:|
| Dataset 2 | 916 of 1,001 | 0.452 mm | 0.302 mm |
| Dataset 3 | 3,876 of 6,001 | 0.252 mm | 0.192 mm |

Position errors use frames with both coordinates available. The depth series also include interpolated values.

## Track a mussel from the frames

The [Zenodo dataset](https://doi.org/10.5281/zenodo.25584748) contains six independent ZIP archives. After running setup, extract the required archives into `code`, merging the dataset folders. For example, the first Dataset 2 frame should be `code/Dataset 2/B4500.tif`.

| Dataset | Frames included | Purpose |
|---|---|---|
| 1 | B0001–B2000 | Development subset, frames only |
| 2 | B4500–B5500 | Primary validation |
| 3 | B18000–B24000 | Secondary validation |

Use desktop MATLAB with Image Processing Toolbox and Computer Vision Toolbox for the full tracker. Without vision.PointTracker, feature tracking is disabled. From the code folder run

```matlab
mussel_tracker_v9(2,'full')
```

Select the supplied bed line and region of interest when prompted. The tracker needs a starting point and may ask for another if it loses the shell. These choices can affect the trajectory. Use 3 for the other validation interval.

See the [walkthrough](examples/walkthrough.md) for event detection and the [analysis guide](code/README.txt) for calibration, outputs and alternative settings. The [annotation tools](code/annotation/README.md) are for collecting new observations.

## Citation and licensing

Cite the software version used and [the accompanying dataset, version 1.0.0](https://doi.org/10.5281/zenodo.25584748). The dataset DOI identifies the measurements and frames. The software release has its own citation.

[MIT](LICENSE) covers the code. [CC BY 4.0](LICENSE-DATA) covers the data and documentation. The Missouri Department of Conservation supported this work.
