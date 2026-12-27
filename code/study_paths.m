function p=study_paths(d)
% All paths resolve relative to this file. Use the original dataset numbers.
assert(isscalar(d) && ismember(d,[2 3]),'Choose Dataset 2 or 3.');
root=fileparts(mfilename('fullpath'));
ds=sprintf('Dataset %d',d);
p.base=fullfile(root,ds);
p.v=fullfile(p.base,'frame_validation_outputs');
p.out=fullfile(root,'Reanalysis',ds);
p.abl=fullfile(p.base,'Ablation');
if d==2
    p.scale=1/35.19;
    p.consensus=fullfile(p.base,'consensus_annotations.csv');
    p.auto=fullfile(p.v,'auto_tracker_results.csv');
    p.manual=fullfile(p.v,'manual_detector_input_minimal.csv');
    p.mb=fullfile(p.v,'manual_run_behavior_bouts_all_minutes.csv');
    p.ab=fullfile(p.v,'auto_run_behavior_bouts_all_minutes.csv');
    p.mt=fullfile(p.v,'manual_run_behavior_trial_summary_minutes.csv');
    p.at=fullfile(p.v,'auto_run_behavior_trial_summary_minutes.csv');
else
    p.scale=1/35.3;
    p.consensus=fullfile(p.base,'consensus_annotations_dataset3.csv');
    p.auto=fullfile(p.v,'autotracker_dataset3_results.csv');
    p.manual=fullfile(p.base,'manual_dataset3_detector_input.csv');
    p.mb=fullfile(p.v,'manual_dataset3_behavior_bouts_all_minutes.csv');
    p.ab=fullfile(p.v,'auto_behavior_bouts_all_minutes_dataset3.csv');
    p.mt=fullfile(p.v,'manual_dataset3_behavior_trial_summary_minutes.csv');
    p.at=fullfile(p.v,'auto_behavior_trial_summary_minutes_dataset3.csv');
end
end
