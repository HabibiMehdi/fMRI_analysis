%% Clear the workspace
clear all
close all

%% SPM setup
addpath /data/pt_02290/Scripts/Toolboxes/spm12/ 
spm fmri

%%
root_dir = '/data/p_02290/Tax_Them_Scans/Derivatives/Phil-stats/second_level/correctTrials_HRFcanon_smooth5mm_dur4_RTmod_motParam6_FD09/YA/FSL_randomise'

cons = dir([root_dir '/*_4D']);
          
stats_files = {'clustere_corrp_tstat1'; 'tfce_corrp_tstat1'};
t_file = 'tstat1.nii.gz';        
          
%%
for iCon = 1:numel(cons)
    %%
    curr_con = cons(iCon).name;
    
    curr_con_dir = [root_dir '/' curr_con]
    
    % get t-value file
    curr_t_file = dir([curr_con_dir '/' curr_con '_' t_file])
        
    if numel(curr_t_file) ~= 1
        error('Not exactly 1 t-value file!')
    end

    curr_t_path = [curr_t_file.folder '/' curr_t_file.name]
    
    % unzip nii.gz archive
    gunzip(curr_t_path)

    % nii file
    curr_t_nii = curr_t_path(1:end-3);

    for iStat = 1:numel(stats_files)
        
        % get stats file
        curr_stats_name = stats_files{iStat}
        
        curr_stats = dir([curr_con_dir '/*' curr_stats_name '.nii.gz'])
        
        if numel(curr_stats) ~= 1
            error('Not exactly 1 stats file!')
        end
        
        curr_stats_path = [curr_stats.folder '/' curr_stats.name]
        
        % unzip nii.gz archive
        gunzip(curr_stats_path)
        
        % nii file
        curr_stats_nii = curr_stats_path(1:end-3);
        
        % threshold stats image
        outname_thresh_img = [curr_con '_' curr_stats_name '_thresh95'];
        
        clear matlabbatch
        matlabbatch{1}.spm.util.imcalc.input = {curr_stats_nii};
        matlabbatch{1}.spm.util.imcalc.output = outname_thresh_img;
        matlabbatch{1}.spm.util.imcalc.outdir = {curr_con_dir};
        matlabbatch{1}.spm.util.imcalc.expression = 'i1 > 0.95';
        matlabbatch{1}.spm.util.imcalc.var = struct('name', {}, 'value', {});
        matlabbatch{1}.spm.util.imcalc.options.dmtx = 0;
        matlabbatch{1}.spm.util.imcalc.options.mask = -1;
        matlabbatch{1}.spm.util.imcalc.options.interp = 0;
        matlabbatch{1}.spm.util.imcalc.options.dtype = 16;
        spm_jobman('run',matlabbatch)
        
        thresh_img_path = [curr_con_dir '/' outname_thresh_img '.nii']
        
        % mask T-value image with thresholded stats image
        outname_thresh_t = [outname_thresh_img '_tstats'];
        
        clear matlabbatch
        matlabbatch{1}.spm.util.imcalc.input = {curr_t_nii;
                                                thresh_img_path};
        matlabbatch{1}.spm.util.imcalc.output = outname_thresh_t;
        matlabbatch{1}.spm.util.imcalc.outdir = {curr_con_dir};
        matlabbatch{1}.spm.util.imcalc.expression = 'i1.*i2';
        matlabbatch{1}.spm.util.imcalc.var = struct('name', {}, 'value', {});
        matlabbatch{1}.spm.util.imcalc.options.dmtx = 0;
        matlabbatch{1}.spm.util.imcalc.options.mask = -1;
        matlabbatch{1}.spm.util.imcalc.options.interp = 0;
        matlabbatch{1}.spm.util.imcalc.options.dtype = 16;
        spm_jobman('run',matlabbatch)
        
    end
    
    
end


