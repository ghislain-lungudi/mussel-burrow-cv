# Comparing event times

Open code in MATLAB and run `setup_validation()`. For Dataset 2, run

```matlab
detect_events_v10(2,'manual','full')
detect_events_v10(2,'auto','full')
```

Compare the burrowing onset times in the two folders under `Reanalysis/Dataset 2/Detector`. For Dataset 3 replace 2 with 3. A positive difference means that the automatic series gave a later onset.

These commands read deposited inputs. To analyse a new tracker run, change p.auto in a working copy of study_paths.m to point to the new tracker CSV. Keep a clean copy for checking the published results.
