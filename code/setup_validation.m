function setup_validation()
% Extract the two validation folders once. Never replace existing files.
root = fileparts(mfilename('fullpath'));
archive = fullfile(fileparts(root),'data','validation.zip');
targets = {fullfile(root,'Dataset 2'),fullfile(root,'Dataset 3')};
if ~any(cellfun(@isfolder,targets))
    unzip(archive,root);
elseif ~all(cellfun(@isfolder,targets))
    error('Incomplete setup. Extract data/validation.zip in a fresh copy of code before adding frames.');
end
check_mussel_results(root);
end
