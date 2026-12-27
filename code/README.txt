Freshwater mussel burrowing in a hydraulic flume
Side-view frames, tracking measurements and MATLAB analysis

Getting started
---------------
Download Mussel_analysis.zip and extract its contents into an empty folder.
The MATLAB files and the Dataset 2 and Dataset 3 folders belong side by
side. The analysis archive contains the measurements needed to check the
main results without downloading any frames.

In MATLAB, make the extracted folder your current folder. Run

    results = check_mussel_results();

This reads the observer consensus, tracker measurements, detector inputs
and bout tables. It checks the calculated values against the archived
summary tables and displays a row for each validation interval.

To regenerate the validation figures and tables from the archived
measurements and compare the algorithm variants, run

    results = run_validation();

New results go to Reanalysis. Repeating a run can replace results there.
The original data folders remain available for comparison.

Interpreting the results
------------------------
The camera recorded a frame every two seconds. In each validation interval,
time starts at zero. The manual and automated positions are compared only
when both coordinates are available. The depth trajectories also include
interpolated samples.

                                              Dataset 2      Dataset 3
Frames in the validation interval                 1,001          6,001
Frames with both positions                          916          3,876
Position RMSE (mm)                             0.452256       0.251562
Depth RMSE (mm)                                0.301765       0.192223
Mean depth difference (mm)                    -0.215879      -0.002253
Detection flag agreement                       0.915085       0.645892
Difference in burrowing onset (min)               +0.60          -3.10

Differences are automated minus manual. The automated detector identified
the start of the burrowing bout 0.60 min later in Dataset 2 and 3.10 min
earlier in Dataset 3. Each validation interval contains one matched bout.

The detection flag records whether a position was available at a given
time. The manual reference has a position at every time, so flag agreement
equals automatic detection coverage here. Event agreement is evaluated
separately. A single trial can leave statistics such as kappa undefined.
The tables use NaN for undefined results.

What each program does
----------------------
study_paths.m selects the corresponding files and calibration. The scale
is 35.19 pixels/mm for Dataset 2 and 35.30 pixels/mm for Dataset 3.
The shell length setting is 81.33 mm.

validate_positions(2) compares the tracker coordinates centroid_x_px and
top_y_px with the consensus point x_top_px and y_top_px. It calculates
the Euclidean distance and converts it to millimetres. The bed elevation
at the horizontal coordinate gives the exposed height above the bed.
Subtracting that height from shell length gives burrowing depth.

compare_trajectories(2) matches the depth and rate series by time, compares
their detection flags and evaluates the archived event and trial tables.
Use 3 in place of 2 for Dataset 3. The archived frame results are under
frame_validation_outputs. Its comparison_outputs subfolder contains the
trajectory, event and trial results.

tracker_ablation_plots() and detector_ablation_plots() use Dataset 2.
The tracker comparison uses vertical errors in pixels. Its depth statistics
use rows with valid positions, so their sample differs from the complete
depth series. The detector comparison uses the saved outputs from the
full, simple and single-scale variants.

To repeat event detection on an archived input, run one command per input.

    detect_events_v10(2,'manual','full')
    detect_events_v10(2,'auto','full')
    detect_events_v10(3,'manual','full')
    detect_events_v10(3,'auto','full')

Use 'simple_detector' or 'no_multiscale' in place of 'full' for the
corresponding alternatives. Each run has a separate output folder.
The validation commands always read the deposited tables. To compare
a new run, point a working copy of study_paths.m to its output files.

Working with the frames
-----------------------
Extract the required frame ZIPs into the same parent folder as the MATLAB
files. Merge the dataset folders and keep their internal paths. Each ZIP
is independent. File_inventory.csv identifies the archive for each file.

Dataset 1    B0001 to B2000       2,000 development frames only
Dataset 2    B4500 to B5500       1,001 primary validation frames
Dataset 3    B18000 to B24000     6,001 secondary validation frames

The endpoints are included. Archived annotation labels such as
Image04500.tif refer to B4500.tif. Match the numeric part within the
dataset. The release contains the selected intervals. A plot covering a
longer recording cannot be reconstructed from these frames alone.

enhance_frames(1) creates enhanced copies for viewing. It also accepts
2 and 3. The tracker reads the B-numbered TIFFs in the dataset folder.

mussel_tracker_v9(2,'full') runs the tracker on Dataset 2. Use 3 for
Dataset 3. Reuse the supplied bed line and region of interest when
prompted. The tracker needs an initial point and may request a new point
if tracking is lost. The alternative tracker settings include
'template_only' and 'no_edge_refinement'. Interactive selections can
affect the resulting trajectories.

review_observers() uses the two Dataset 2 observer tables and the
corresponding frames. It writes a new review separately. The published
validation uses the supplied consensus tables. The Dataset 3 archive
includes the consensus rather than individual observer tables.

Software
--------
Use desktop MATLAB with graphics support. The image workflow uses Image
Processing Toolbox. For feature tracking, install Computer Vision Toolbox.
Without vision.PointTracker the tracker disables that component. To check
dependencies for your installation, run the following from the project
folder in MATLAB.

    files = dir('*.m');
    [~,products] = matlab.codetools.requiredFilesAndProducts({files.name});
    disp({products.Name})
