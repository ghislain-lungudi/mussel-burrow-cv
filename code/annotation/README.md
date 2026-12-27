# Collecting new observations

Use a separate empty working folder with copies of the B-numbered TIFF frames and bed_line.mat. The scripts write results into the selected folder. Keep it separate from the archived validation folders.

Set params.annotator_id to A1 or A2 in apex_manual_tracking.m for each independent observer. After both CSVs are available, run inter_annotator_comparison.m on that folder. Check the scale and other experiment settings before starting. See the [annotation protocol](../../docs/annotation_guide.md).

For the existing Dataset 2 observer tables, use review_observers() from code after setup and frame extraction. Dataset 3 includes the consensus only.
