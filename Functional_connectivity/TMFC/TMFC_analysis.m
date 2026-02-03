
clear all
close all

%% Add SPM & TMFC
addpath /data/pt_02907/Scripts/Toolboxes/spm25/spm
spm fmri

addpath(genpath('/data/pt_02907/Scripts/Toolboxes/TMFC/TMFC_v1.8.0'))
TMFC

%% Setting up computation parameters

clear tmfc

% Sequential or parallel computing (0 or 1)
tmfc.defaults.parallel = 1; % Parallel
% Store temporary files during GLM estimation in RAM or on disk
tmfc.defaults.resmem = true; % RAM
% How much RAM can be used at the same time during GLM estimation
tmfc.defaults.maxmem = 2^35; % 32 GB
% Seed-to-voxel and ROI-to-ROI analyses
tmfc.defaults.analysis = 2; % 1: seed-to-voxel & ROI-to-ROI; 2: ROI-to-ROI only; 3: seed-to-voxel only

%% Setting up paths

% The path where all results will be saved
tmfc.project_path = '/data/pt_02907/Derivatives/TMFC/MainTask/excludedNaNs_HRFcanon_motionRegs24_FD09_aCompCor10_smooth5mm_MNI152NLin2009cAsym'

% Define paths to individual subject SPM.mat files
first_level_dir = '/data/pt_02907/Derivatives/First_level_analysis/results/MainTask/excludedNaNs_HRFcanon_motionRegs24_FD09_aCompCor10_smooth5mm_MNI152NLin2009cAsym';

subj_nums = [1:5 7:9 12 14:16 18:19 21:36 38:47];

% set up paths
for iSub = 1:numel(subj_nums)
    
    curr_sub = subj_nums(iSub);
    curr_sub_string = ['sub-' num2str(curr_sub,'%02i')];
    curr_sub_dir = [first_level_dir '/' curr_sub_string];
    curr_SPM_mat = [curr_sub_dir '/SPM.mat'];
    
    if numel(dir(curr_SPM_mat)) ~= 1
        error('Not exactly 1 SPM.mat file found!')
    end
    
    tmfc.subjects(iSub).path = curr_SPM_mat;
    
end

%% Select ROIs
ROI_set_name = 'ICAcomps';

ROI_dir = '/data/pt_02907/Derivatives/ICA/gift_output/ses1_ConcLoc_smooth5mm_MNI152NLin2009cAsym_MDL_designMat_HRFcanon_TMSsubs/ConcLoc_one_sample_ttest_results/Binarized_comps/Selected';
ROIs = dir([ROI_dir '/*.nii']);

ROI_paths = cell(numel(ROIs), 1);
for iNet = 1:numel(ROIs)
    
    curr_ROI = ROIs(iNet);
    curr_ROI_path = [curr_ROI.folder '/' curr_ROI.name];
    
    ROI_paths(iNet) = {curr_ROI_path};
    
end

% ROI set generation
ROI_paths = char(ROI_paths);
ROI_type = 'binary_images';
[ROI_set] = ROI_set_generation(tmfc,ROI_set_name,ROI_paths,ROI_type);

tmfc.ROI_set(1) = ROI_set;

clear ROI_set

ROI_set_number = 1; % Select ROI set
start_sub = 1; % Start from the 1st subject


%% Set up conditions for LSS regression

% Define conditions of interest (see tmfc_conditions_GUI, nested function:
% [cond_list] = generate_conditions(SPM_path))
%
% tmfc.LSS.conditions(1).sess   = 1; (see SPM.Sess)   
% tmfc.LSS.conditions(1).number = 1; (see SPM.Sess.U)
% tmfc.LSS.conditions(1).name = 'Task_A'; (see SPM.Sess.U.name)
% tmfc.LSS.conditions(1).file_name = '[Sess_1]_[Cond_1]_[Task_A]';  (i.e.: ['[Sess_' num2str(iSess) ']_[Cond_' num2str(jCond) ']_[' regexprep(char(SPM.Sess(iSess).U(jCond).name(1)),' ','_') ']'];)
% tmfc.LSS.conditions(2).sess   = 1;
% tmfc.LSS.conditions(2).number = 2;
% tmfc.LSS.conditions(2).name = 'Task_B';
% tmfc.LSS.conditions(2).file_name = '[Sess_1]_[Cond_2]_[Task_B]';  

% Alternatively, use tmfc_conditions_GUI to select conditions of interest
% [conditions] = tmfc_conditions_GUI(tmfc.subjects(1).path,3);
% tmfc.LSS.conditions = conditions;

curr_SPM_mat = tmfc.subjects(start_sub).path;
load(curr_SPM_mat);
cond_list = {}; 
n_cond = 1;
for iSess = 1:length(SPM.Sess)
    for jCond = 1:length({SPM.Sess(iSess).U(:).name})
        cond_list(n_cond).sess = iSess;
        cond_list(n_cond).number = jCond;
        cond_list(n_cond).name = char(SPM.Sess(iSess).U(jCond).name);
        cond_list(n_cond).list_name = [char(SPM.Sess(iSess).U(jCond).name) ' (Sess' num2str(iSess) ', Cond' num2str(jCond) ')'];
        cond_list(n_cond).file_name = ['[Sess_' num2str(iSess) ']_[Cond_' num2str(jCond) ']_[' ...
                                  regexprep(char(SPM.Sess(iSess).U(jCond).name),' ','_') ']'];
        n_cond = n_cond + 1;
    end 
end

tmfc.LSS.conditions = cond_list;

%% Run LSS regression
start_sub = 1; % Start from the 1st subject
[sub_check] = tmfc_LSS(tmfc,start_sub);

%% BSC-LSS

% Extract and correlate average beta series for conditions of interest
% First eigenvariate is extracted by default
% To extract mean beta series, enter the following line: 
% tmfc.ROI_set(ROI_set_number).BSC = 'mean';

ROI_set_number = 1; % Select ROI set
[sub_check,contrasts] = tmfc_BSC(tmfc,ROI_set_number);

%% BSC: Define basic contrasts vs. rests
% Default contrasts info
clear contrasts 
nCond = numel(cond_list);
for iCond = 1:nCond
    contrasts(iCond).title = cond_list(iCond).file_name;
    contrasts(iCond).weights = zeros(1,nCond);
    contrasts(iCond).weights(1,iCond) = 1;
end

%% BSC-LSS: Define new contrasts
iCon = numel(contrasts) + 1;

contrasts(iCon).title = 'Active_S_high_vs_low_sound';
contrasts(iCon).weights = [1 1 -1 -1 0 0 0 0 ...
                           0 0 0 0 0 0 0 0];
iCon = iCon + 1;

contrasts(iCon).title = 'Active_S_high_vs_low_action';
contrasts(iCon).weights = [1 -1 1 -1 0 0 0 0 ...
                           0 0 0 0 0 0 0 0];
%iCon = iCon + 1;

%% Calculate new contrasts
tmfc.ROI_set(ROI_set_number).contrasts.BSC = contrasts;

type = 3;  % BSC-LSS
contrast_number = 1:numel(contrasts);
[sub_check] = tmfc_ROI_to_ROI_contrast(tmfc,type,contrast_number,ROI_set_number);
[sub_check] = tmfc_seed_to_voxel_contrast(tmfc,type,contrast_number,ROI_set_number);

%% FIR task regression (regress out co-activations and save residual time series)

% FIR window length in [s]
tmfc.FIR.window = 24;
% Number of FIR time bins
tmfc.FIR.bins = 24;

% Run FIR task regression
[sub_check] = tmfc_FIR(tmfc,start_sub);

%% LSS regression after FIR task regression (use residual time series)

% Define conditions of interest
tmfc.LSS_after_FIR.conditions = tmfc.LSS.conditions;

% Run LSS regression
[sub_check] = tmfc_LSS_after_FIR(tmfc,start_sub);

%% BSC-LSS after FIR task regression (use residual time series)

% Extract and correlate average beta series for conditions of interest
% First eigenvariate is extracted by default
% To extract mean beta series, enter the following line: 
% tmfc.ROI_set(ROI_set_number).BSC_after_FIR = 'mean';

ROI_set_number = 1; % Select ROI set
[sub_check,~] = tmfc_BSC_after_FIR(tmfc,ROI_set_number);

%% BSC-LSS: Update contrasts info
% The tmfc_BSC_after_FIR function creates default contrasts for each
% condition of interest (i.e., Condition > Baseline)
tmfc.ROI_set(ROI_set_number).contrasts.BSC_after_FIR = contrasts;

type = 4;  % BSC-LSS after FIR
contrast_number = 1:numel(contrasts);
[sub_check] = tmfc_ROI_to_ROI_contrast(tmfc,type,contrast_number,ROI_set_number);
[sub_check] = tmfc_seed_to_voxel_contrast(tmfc,type,contrast_number,ROI_set_number);

%% BGFC

% Calculate background functional connectivity (BGFC)
[sub_check] = tmfc_BGFC(tmfc,ROI_set_number,start_sub);

%% gPPI

% Define conditions of interest (see tmfc_conditions_GUI, nested function:
% [cond_list] = generate_conditions(SPM_path)):
%
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(1).sess   = 1; (see SPM.Sess)   
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(1).number = 1; (see SPM.Sess.U)
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(1).pmod   = 1; (see SPM.Sess.U.P)
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(1).name = 'Task_A'; (see SPM.Sess.U.name(kPmod))
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(1).file_name = '[Sess_1]_[Cond_1]_[Task_A]';
% (i.e.: ['[Sess_' num2str(iSess) ']_[Cond_' num2str(jCond) ']_[' regexprep(char(SPM.Sess(iSess).U(jCond).name(kPmod)),' ','_') ']'];)
%
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(2).sess   = 1;
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(2).number = 2;
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(2).pmod   = 1;
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(2).name = 'Task_B';
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(2).file_name = '[Sess_1]_[Cond_2]_[Task_B]';  
%
% If GLMs contain parametric or time modulators, add the following fields:
% First modulator for second condition:
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(3).sess   = 1; 
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(3).number = 2;
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(3).pmod   = 2;
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(3).name = 'Task_BxModulator1^1';
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(3).file_name = '[Sess_1]_[Cond_2]_[Task_BxModulator1^1]'; 
% Second modulator for second condition:
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(4).sess   = 1; 
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(4).number = 2; 
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(4).pmod = 3; 
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(4).name = 'Task_BxModulator2^1'; 
% tmfc.ROI_set(ROI_set_number).gPPI.conditions(4).file_name = '[Sess_1]_[Cond_2]_[Task_BxModulator2^1]'; 

% Alternatively, use tmfc_conditions_GUI to select conditions of interest
% [conditions] = tmfc_conditions_GUI(tmfc.subjects(1).path,2);
% tmfc.ROI_set(ROI_set_number).gPPI.conditions = conditions;
% clear conditions

tmfc.ROI_set(ROI_set_number).gPPI.conditions = cond_list;

%% VOI extraction
[sub_check] = tmfc_VOI(tmfc,ROI_set_number,start_sub);

%% PPI calculation
% Mean centering is enabled by default
% To disable mean centering of PSY regressor prior to PPI term calculation,
% enter the following line: 
% tmfc.ROI_set(ROI_set_number).PPI_centering = 'no_mean_centering';
%
% Whitening inversion is enabled by default to avoid double prewhitening:
% To disable whitening inversion enter the following line:
% tmfc.ROI_set.PPI_whitening = 'none';

[sub_check] = tmfc_PPI(tmfc,ROI_set_number,start_sub);

%% gPPI calculation
[sub_check,~] = tmfc_gPPI(tmfc,ROI_set_number,start_sub);

%% gPPI: Calculate new contrasts
tmfc.ROI_set(ROI_set_number).contrasts.gPPI = contrasts;

type = 1; % gPPI
contrast_number = 1:numel(contrasts);
[sub_check] = tmfc_ROI_to_ROI_contrast(tmfc,type,contrast_number,ROI_set_number);
[sub_check] = tmfc_seed_to_voxel_contrast(tmfc,type,contrast_number,ROI_set_number);

%% gPPI-FIR (gPPI model with psychological regressors defined by FIR functions)

% Define FIR parameters for gPPI-FIR
tmfc.ROI_set(ROI_set_number).gPPI_FIR.window = 24;   % FIR window length in [s]
tmfc.ROI_set(ROI_set_number).gPPI_FIR.bins = 24;     % Number of FIR time bins

% gPPI-FIR calculation
[sub_check,~] = tmfc_gPPI_FIR(tmfc,ROI_set_number,start_sub);

%% gPPI: Update contrasts info
% The tmfc_gPPI_FIR function creates default contrasts for each
% condition of interest (i.e., Condition > Baseline)
tmfc.ROI_set(ROI_set_number).contrasts.gPPI_FIR = contrasts;

% Calculate new contrasts
type = 2; % gPPI-FIR
contrast_number = 48:numel(contrasts);
[sub_check] = tmfc_ROI_to_ROI_contrast(tmfc,type,contrast_number,ROI_set_number);
[sub_check] = tmfc_seed_to_voxel_contrast(tmfc,type,contrast_number,ROI_set_number);

%% Results: Plots & Stats
dir_results = '/data/pt_02907/Derivatives/TMFC/MainTask/excludedNaNs_HRFcanon_motionRegs24_FD09_aCompCor10_smooth5mm_MNI152NLin2009cAsym/ROI_sets/ICAcomps/BSC_LSS_after_FIR/ROI_to_ROI';

%%% Define the names of your contrasts that you want to analyze at the group level

% contrast names as in filenames
contrast_names = {'Sess_1*S_highS_highA'; 'Sess_1*S_highS_lowA'; 
                  'Sess_1*S_lowS_highA'; 'Sess_1*S_lowS_lowA'; 
                  'Sess_1*A_highS_highA'; 'Sess_1*A_highS_lowA'; 
                  'Sess_1*A_lowS_highA'; 'Sess_1*A_lowS_lowA';
                  'Sess_2*S_highS_highA'; 'Sess_2*S_highS_lowA'; 
                  'Sess_2*S_lowS_highA'; 'Sess_2*S_lowS_lowA'; 
                  'Sess_2*A_highS_highA'; 'Sess_2*A_highS_lowA'; 
                  'Sess_2*A_lowS_highA'; 'Sess_2*A_lowS_lowA';
                  'Active_S_high_vs_low_sound'; 'Active_S_high_vs_low_action';
                  };
              
% corresponding contrast names for output files and figures
contrast_names_out = {'Active_S_highS_highA'; 'Active_S_highS_lowA'; 
                  'Active_S_lowS_highA'; 'Active_S_lowS_lowA'; 
                  'Active_A_highS_highA'; 'Active_A_highS_lowA'; 
                  'Active_A_lowS_highA'; 'Active_A_lowS_lowA';
                  'Sham_S_highS_highA'; 'Sham_S_highS_lowA'; 
                  'Sham_S_lowS_highA'; 'Sham_S_lowS_lowA'; 
                  'Sham_A_highS_highA'; 'Sham_A_highS_lowA'; 
                  'Sham_A_lowS_highA'; 'Sham_A_lowS_lowA';
                  'Active_S_high_vs_low_sound'; 'Active_S_high_vs_low_action';
                  };
              
% corresponding contrast labels for plots
contrast_labels = {'Active: S highS-highA vs Rest'; 'Active: S highS-lowA vs Rest';
                   'Active: S lowS-highA vs Rest'; 'Active: S lowS-lowA vs Rest'; 
                   'Active: A highS-highA vs Rest'; 'Active: A highS-lowA vs Rest';
                   'Active: A lowS-highA vs Rest'; 'Active: A lowS-lowA vs Rest';
                   'Sham: S highS-highA vs Rest'; 'Sham: S highS-lowA vs Rest';
                   'Sham: S lowS-highA vs Rest'; 'Sham: S lowS-lowA vs Rest'; 
                   'Sham: A highS-highA vs Rest'; 'Sham: A highS-lowA vs Rest';
                   'Sham: A lowS-highA vs Rest'; 'Sham: A lowS-lowA vs Rest';
                   'Active: S high vs low sound'; 'Active: S high vs low action';
                   };

corrections = {{'uncorr' 0.001};
               {'uncorr' 0.005};
               {'uncorr' 0.01};
               {'uncorr' 0.05}; 
                {'FDR' 0.05};
                {'Bonf' 0.05}};
       
use_network_labels = 0;
networks = {'SomatomotorB';'VisualB';'DorsalAttnB';'VisualA';'ControlC';
            'Auditory';'DefaultC';'TempPar';'SalVenAttnA';'BasalGanglia';
            'CingOperc';'SomatomotorA';'SemControlA';'HigherVisual';
            'SalVenAttnB-MFG'; 'DefaultA'; 'Cerebellar'; 'DorsalAttnA'; 
            'SemControlB'; 'ATL'; 'SalVenAttnB'};
       
restrict_networks = 0;
selected_networks = [2 4 14 1 12 3 18 9 15 21 6 8 10 17 5 11 13 19 20 7 16];

if restrict_networks
    networks = networks(selected_networks);
end

create_plots = 0;
plot_outdir = [dir_results '/Plots'];
mkdir(plot_outdir)

%%
logtable = table;
logrow = 1;

for iCon = 1:numel(contrast_names)
    %%
    curr_con = contrast_names{iCon};
    curr_con_out = contrast_names_out{iCon};
    curr_con_label = contrast_labels{iCon};

    % Load gPPI matrices for the 'TaskA_vs_TaskB' contrast (contrast # 3)
    clear M matrices conval_1 thresholded_1
    for iSub = 1:numel(subj_nums) %numel(con_files)
        
        curr_subj_num = subj_nums(iSub);
        curr_subj_string = ['Subject_' num2str(curr_subj_num,'%04i')]
        
        curr_con_file = dir([dir_results '/' curr_subj_string '_*[' curr_con ']*'])
        
        if numel(curr_con_file) > 1
            curr_con_file = curr_con_file(1);
        elseif numel(curr_con_file) == 0
            error('Not exactly 1 con-image found!')
        end
        
        curr_con_file_path = [curr_con_file.folder '/' curr_con_file.name];

        M(iSub).paths = struct2array(load(curr_con_file_path));
    
    end

    matrices = cat(3,M(:).paths);
    
    %% save matrices
    save([dir_results '/Contrast_' num2str(iCon,'%04i') '_' curr_con_out '_allSubs.mat'], 'matrices')

    %% subselection of networks
    if restrict_networks 
        matrices = matrices(selected_networks, selected_networks, :);
    end
    
    %%
    for iCorr = 1:numel(corrections)
    
        correction = corrections{iCorr}{1};
        alpha = corrections{iCorr}{2};

        % Perform one-sample t-test (two-sided) 
        contrast = 1; % A > B effect
        [thresholded_1,pval,tval,conval_1] = tmfc_ttest(matrices,contrast,alpha,correction); 
        
        contrast = -1; % B > A effect
        [thresholded_2,pval_2,tval_2,conval_2] = tmfc_ttest(matrices,contrast,alpha,correction); 
        
        %% Plot results
        if create_plots 

            f1 = figure(3); 
            f1.Position = [100,100,1900,600];
            f1.Color = 'white';
            try
                sgtitle(curr_con_label);
            catch
                suptitle(curr_con_label);
            end
            subplot(1,3,1); imagesc(conval_1);        title('Group mean'); axis square; colorbar; caxis(tmfc_axis(conval_1,1));
            if use_network_labels
                xticks(1:numel(networks))
                xticklabels(networks)
                yticks(1:numel(networks))
                yticklabels(networks)
            end

            subplot(1,3,2); imagesc(thresholded_1);   title(['A>B [p<' num2str(alpha) '(' correction ')]']); axis square; colorbar;
            if use_network_labels
                xticks(1:numel(networks))
                xticklabels(networks)
                yticks(1:numel(networks))
                yticklabels(networks)
            end

            subplot(1,3,3); imagesc(thresholded_2);   title(['B>A [p<' num2str(alpha) '(' correction ')]']); axis square; colorbar;
            if use_network_labels
                xticks(1:numel(networks))
                xticklabels(networks)
                yticks(1:numel(networks))
                yticklabels(networks)
            end

            colormap(subplot(1,3,2),'parula')
            colormap(subplot(1,3,3),'parula')
            colormap(subplot(1,3,1),'redblue')
            %set(findall(gcf,'-property','FontSize'),'FontSize',16)

            clear type contrasts contrast_number

            %%
            saveas(f1, [plot_outdir '/' curr_con_out '_' num2str(alpha) '_' correction '_withNetLabels.png'])
            
        end

    end
    
    %%
    for iNet = 1:numel(networks)
        network_i = networks{iNet};
        
        for jNet = iNet+1:numel(networks)-1
            network_j = networks{jNet};
            
            logtable.contrast(logrow) = {curr_con_out};
            logtable.network1(logrow) = {network_i};
            logtable.network2(logrow) = {network_j};
            logtable.comparison(logrow) = {'A>B'};
            logtable.p(logrow) = pval(iNet,jNet);
            logtable.T(logrow) = tval(iNet,jNet);
            logtable.mean_con(logrow) = conval_1(iNet,jNet);
            logrow = logrow + 1;
            
            logtable.contrast(logrow) = {curr_con_out};
            logtable.network1(logrow) = {network_i};
            logtable.network2(logrow) = {network_j};
            logtable.comparison(logrow) = {'A<B'};
            logtable.p(logrow) = pval_2(iNet,jNet);
            logtable.T(logrow) = tval_2(iNet,jNet);
            logtable.mean_con(logrow) = conval_2(iNet,jNet);
            logrow = logrow + 1;
            
        end
    end

end

logtable.p_BonfROI = (logtable.p .* numel(networks));
logtable.p_BonfROI(logtable.p_BonfROI > 1) = 1;

stats_outdir = [dir_results '/Stats'];
mkdir(stats_outdir)
writetable(logtable, [stats_outdir '/logtable.xlsx'])

%% Save TMFC project *.mat file
save(fullfile(data.stat_path,'TMFC_project.mat'),'tmfc');
