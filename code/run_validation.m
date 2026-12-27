function results = run_validation()
% Regenerate the validation tables and figures from the archived measurements.
results=check_mussel_results();
for d=2:3
    p=study_paths(d);
    validate_positions(d);
    compare_trajectories(d);
    a=readtable(fullfile(p.out,'Frame_validation','frame_localization_metrics.csv'));
    b=readtable(fullfile(p.out,'Comparisons','trajectory_summary_metrics.csv'));
    c=readtable(fullfile(p.out,'Comparisons','event_summary_metrics.csv'));
    j=d-1;
    checkRow(a,'rmse_euclid_mm',results.PositionRMSE_mm(j));
    checkRow(b,'mask_agreement_fraction',results.MaskAgreement(j));
    checkRow(b,'rmse_burrow_mm',results.DepthRMSE_mm(j));
    checkRow(c,'BURROW_median_onset_error_min',results.OnsetDifference_min(j));
end
tracker_ablation_plots();
detector_ablation_plots();
disp('Validation complete. See the Reanalysis folder.');
end

function checkRow(t,key,x)
v=t.value(strcmp(string(t.metric),key));
assert(isscalar(v) && abs(v-x)<1e-8,'Check regenerated %s',key);
end
