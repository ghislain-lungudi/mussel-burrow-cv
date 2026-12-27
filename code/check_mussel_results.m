function results = check_mussel_results(root)
% Run from the extracted package.
% With no argument, search beside this function. Reads CSVs only.
if nargin==0, root=fileparts(mfilename('fullpath')); end
rows=zeros(2,9);
for d=2:3
    base=fullfile(root,sprintf('Dataset %d',d));
    v=fullfile(base,'frame_validation_outputs');
    if d==2
        n=1001; scale=35.19;
        c=readtable(fullfile(base,'consensus_annotations.csv'));
        a=readtable(fullfile(v,'auto_tracker_results.csv'));
        b=readtable(fullfile(v,'manual_detector_input_minimal.csv'));
        mb='manual_run_behavior_bouts_all_minutes.csv';
        ab='auto_run_behavior_bouts_all_minutes.csv';
    else
        n=6001; scale=35.30;
        c=readtable(fullfile(base,'consensus_annotations_dataset3.csv'));
        a=readtable(fullfile(v,'autotracker_dataset3_results.csv'));
        b=readtable(fullfile(base,'manual_dataset3_detector_input.csv'));
        mb='manual_dataset3_behavior_bouts_all_minutes.csv';
        ab='auto_behavior_bouts_all_minutes_dataset3.csv';
    end
    f=(1:n)'; t=2*(f-1);
    assert(isequal(f,a.frame,c.frame_idx) && isequal(t,a.time_s,b.time_s,c.time_s), ...
        'Unexpected frame order or time base for Dataset %d',d);
    r=hypot(a.centroid_x_px-c.x_top_px,a.top_y_px-c.y_top_px)/scale;
    r=r(isfinite(r));
    e=a.burrow_smooth_mm-b.burrow_smooth_mm;
    e=e(isfinite(e));
    assert(all(ismember(a.mask_detected,[0 1])) && all(ismember(b.mask_detected,[0 1])));
    agreement=mean(a.mask_detected==b.mask_detected);
    onset=oneStart(fullfile(v,ab))-oneStart(fullfile(v,mb));
    comp=fullfile(v,'comparison_outputs');
    for file=["trajectory_summary_metrics.csv","comparison_summary_metrics.csv"]
        tab=readtable(fullfile(comp,file),'TextType','string');
        compareValue(tab,'mask_agreement_fraction',agreement);
        compareValue(tab,'rmse_burrow_mm',sqrt(mean(e.^2)));
        compareValue(tab,'bias_burrow_mm',mean(e));
    end
    loc=readtable(fullfile(v,'frame_localization_metrics.csv'));
    compareValue(loc,'rmse_euclid_mm',sqrt(mean(r.^2)));
    compareValue(loc,'n_valid_both',numel(r));
    events=readtable(fullfile(comp,'event_summary_metrics.csv'));
    compareValue(events,'BURROW_median_onset_error_min',onset);
    rows(d-1,:)=[d,n,numel(r),sqrt(mean(r.^2)),numel(e),sqrt(mean(e.^2)),mean(e),agreement,onset];
end
results=array2table(rows,'VariableNames',{'Dataset','Frames','ValidPositions','PositionRMSE_mm',...
    'DepthPairs','DepthRMSE_mm','DepthBias_mm','MaskAgreement','OnsetDifference_min'});
disp(results)
end
function s=oneStart(file)
a=readtable(file);
s=a.start_time_min(strcmpi(string(a.bout_type),'BURROW'));
assert(isscalar(s) && isfinite(s),'Expected one burrowing bout in %s',file);
end

function compareValue(tab,key,x)
y=tab.value(strcmp(string(tab.metric),key));
assert(isscalar(y) && abs(y-x)<1e-8,'Review %s in the archived summary.',key);
end
