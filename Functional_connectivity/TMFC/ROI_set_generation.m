% -------------------------------------------------------------------------
% Select ROIs, create ROI masks and remove heavily cropped ROIs
function [ROI_set] = ROI_set_generation(tmfc,ROI_set_name,ROI_paths,ROI_type)
    
    swd = pwd;
    nSub = length(tmfc.subjects);

    ROI_set.set_name = ROI_set_name;
    ROI_set.type = ROI_type;

    SPM = load(tmfc.subjects(1).path).SPM;
    XYZ   = SPM.xVol.XYZ;
    XYZmm = SPM.xVol.M(1:3,:)*[XYZ; ones(1,size(XYZ,2))];

    switch ROI_type
        % -----------------------------------------------------------------
        case 'binary_images'
            %ROI_paths = spm_select(inf,'any','Select ROI masks',{},pwd);
            if ~isempty(ROI_paths)
                for iROI = 1:size(ROI_paths,1)
                    [~, ROI_set.ROIs(iROI).name, ~] = fileparts(deblank(ROI_paths(iROI,:)));
                    ROI_set.ROIs(iROI).path = deblank(ROI_paths(iROI,:));
                    ROI_set.ROIs(iROI).path_masked = fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs',[ROI_set.ROIs(iROI).name '_masked.nii']);
                end
            else
                ROI_set = [];
                warning('ROIs not selected.');  return;
            end     
        % -----------------------------------------------------------------
        case 'fixed_spheres'
            ROI_FS = select_ROIs_case_2();
            if ~isempty(ROI_FS)
                for iROI = 1:size(ROI_FS,2)
                    ROI_set.ROIs(iROI).name = ROI_FS(iROI).ROI_name;
                    ROI_set.ROIs(iROI).path_masked = fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs',[ROI_set.ROIs(iROI).name '_masked.nii']);
                    ROI_set.ROIs(iROI).X = ROI_FS(iROI).X;
                    ROI_set.ROIs(iROI).Y = ROI_FS(iROI).Y;
                    ROI_set.ROIs(iROI).Z = ROI_FS(iROI).Z;
                    ROI_set.ROIs(iROI).radius = ROI_FS(iROI).radius;    
                end
            else
                ROI_set = [];
                warning('ROIs not selected.');  return;
            end
        % -----------------------------------------------------------------
        case 'moving_sphreres_inside_fixed_spheres'
            ROI_MS = select_ROIs_case_3();
            if ~isempty(ROI_MS)                
                for iROI = 1:size(ROI_MS,2)
                    ROI_set.ROIs(iROI).name = ROI_MS(iROI).ROI_name;
                    for iSub = 1:nSub
                        ROI_set.ROIs(iROI).path_masked(iSub).subjects = fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs',...
                            tmfc.subjects(iSub).name,[ROI_set.ROIs(iROI).name '_masked.nii']);
                    end
                    ROI_set.ROIs(iROI).X = ROI_MS(iROI).X;
                    ROI_set.ROIs(iROI).Y = ROI_MS(iROI).Y;
                    ROI_set.ROIs(iROI).Z = ROI_MS(iROI).Z;
                    ROI_set.ROIs(iROI).moving_radius = ROI_MS(iROI).moving_radius;    
                    ROI_set.ROIs(iROI).fixed_radius = ROI_MS(iROI).fixed_radius;    
                end
            else
                ROI_set = [];
                warning('ROIs not selected.');  return;
            end
        % -----------------------------------------------------------------
        case 'moving_sphreres_inside_binary_images'
            ROI_paths = spm_select(inf,'any','Select ROI masks',{},pwd);
            if ~isempty(ROI_paths)
                for iROI = 1:size(ROI_paths,1)
                    [~, ROI_set.ROIs(iROI).name, ~] = fileparts(deblank(ROI_paths(iROI,:)));
                    ROI_set.ROIs(iROI).path = deblank(ROI_paths(iROI,:));
                    for iSub = 1:nSub
                        ROI_set.ROIs(iROI).path_masked(iSub).subjects = fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs',...
                            tmfc.subjects(iSub).name,[ROI_set.ROIs(iROI).name '_masked.nii']);
                    end
                end
            else
                ROI_set = [];
                warning('ROIs not selected.');  return;
            end
            radius_vector = select_ROIs_case_4(size(ROI_paths,1));
            if ~isempty(radius_vector)
                for iROI = 1:size(ROI_paths,1)
                    ROI_set.ROIs(iROI).radius = radius_vector(iROI);
                end
            else
                ROI_set = [];
                warning('ROIs not selected.');  return;
            end
    end

    % ---------------------------------------------------------------------
    % Select omnibus F-contrast threshold
    if strcmp(ROI_type,'moving_sphreres_inside_fixed_spheres') || strcmp(ROI_type,'moving_sphreres_inside_binary_images')
        [Fthresh, Fmask] = F_contrast_GUI();
        if isempty(Fthresh)
            ROI_set = [];
            warning('ROIs not selected.');  return;
        end
    end

    % ---------------------------------------------------------------------
    % Clear & create 'Masked_ROIs' folder
%     if isdir(fullfile(tmfc.project_path,'ROI_sets',ROI_set_name))
%         rmdir(fullfile(tmfc.project_path,'ROI_sets',ROI_set_name),'s');
%     end

    if ~isdir(fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs'))
        mkdir(fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs'));
    end

    if strcmp(ROI_type,'moving_sphreres_inside_fixed_spheres') || strcmp(ROI_type,'moving_sphreres_inside_binary_images')
        for iSub = 1:nSub
            mkdir(fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs',tmfc.subjects(iSub).name));
        end
    end

    % ---------------------------------------------------------------------    
    % Create group mean binary mask
    for iSub = 1:nSub
        sub_mask{iSub,1} = [tmfc.subjects(iSub).path(1:end-7) 'mask.nii'];
    end
    group_mask = fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs','Group_mask.nii');

    if nSub == 1
        copyfile(sub_mask{1,1},group_mask);
    else
        spm_imcalc(sub_mask,group_mask,'prod(X)',{1,0,1,2});
    end

    % ---------------------------------------------------------------------
    % Calculate F-contrast for all conditions of interest
    if strcmp(ROI_type,'moving_sphreres_inside_fixed_spheres') || strcmp(ROI_type,'moving_sphreres_inside_binary_images')
        % Contrast weights
        [conditions] = tmfc_conditions_GUI(tmfc.subjects(1).path,1);
        cond_col = [];
        if isstruct(conditions)
            for iCond = 1:length(conditions)
                FCi = [];
                FCi = SPM.Sess(conditions(iCond).sess).Fc(conditions(iCond).number).i; 
                try
                    FCp = []; 
                    FCp = SPM.Sess(conditions(iCond).sess).Fc(conditions(iCond).number).p; 
                    FCi = FCi(FCp==conditions(iCond).pmod);
                end
                cond_col = [cond_col SPM.Sess(conditions(iCond).sess).col(FCi)];
            end 
            weights = zeros(length(cond_col),size(SPM.xX.X,2));
            for iCond = 1:length(cond_col)
                weights(iCond,cond_col(iCond)) = 1;
            end
            % Estimate contrasts
            w = waitbar(0,'Please wait...','Name','Calculating F-contrasts');
            for iSub = 1:nSub
                matlabbatch{1}.spm.stats.con.spmmat = {tmfc.subjects(iSub).path};
                matlabbatch{1}.spm.stats.con.consess{1}.fcon.name = 'F_omnibus';
                matlabbatch{1}.spm.stats.con.consess{1}.fcon.weights = weights;
                matlabbatch{1}.spm.stats.con.consess{1}.fcon.sessrep = 'none';
                matlabbatch{1}.spm.stats.con.delete = 0;
                spm_get_defaults('cmdline',true);
                spm_jobman('run',matlabbatch);
                clear matlabbatch
                try
                    waitbar(iSub/nSub,w,['Subject No ' num2str(iSub,'%.f')]);
                end
            end
            try
                close(w);
            end
        else
            fprintf(2,'ROI set not selected.\n');
            ROI_set = []; return;
        end
    end

    % ---------------------------------------------------------------------
    % Create spheres
    if ~strcmp(ROI_type,'binary_images')
        w = waitbar(0,'Please wait...','Name','Creating spherical masks');
    end

    switch ROI_type
        %------------------------------------------------------------------
        case 'fixed_spheres' 
            for iROI = 1:size(ROI_FS,2)
                job.spmmat = {tmfc.subjects(1).path};
                job.name = fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs',ROI_FS(iROI).ROI_name);
                job.roi{1}.sphere.centre = [ROI_FS(iROI).X ROI_FS(iROI).Y ROI_FS(iROI).Z];
                job.roi{1}.sphere.radius = ROI_FS(iROI).radius;
                job.roi{1}.sphere.move.fixed = 1;
                job.expression = 'i1';
                tmfc_create_spheres(job);
                clear job
                try
                    waitbar(iROI/size(ROI_FS,2),w,['ROI No ' num2str(iROI,'%.f')]);
                end
            end
        %------------------------------------------------------------------  
        case 'moving_sphreres_inside_fixed_spheres'
            start_time = tic;
            count_sub = 1;
            %cleanupObj = onCleanup(@unfreeze_after_ctrl_c);
            for iSub = 1:nSub
                SPM = load(tmfc.subjects(iSub).path).SPM;
                for jROI = 1:size(ROI_MS,2)
                    job.spmmat = {tmfc.subjects(iSub).path};
                    job.name = fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs',tmfc.subjects(iSub).name,ROI_MS(jROI).ROI_name);
                    job.roi{1}.spm.spmmat = {tmfc.subjects(iSub).path};
                    job.roi{1}.spm.contrast = length(SPM.xCon);
                    job.roi{1}.spm.conjunction = 1;
                    job.roi{1}.spm.threshdesc = 'none';
                    job.roi{1}.spm.thresh = Fthresh;
                    job.roi{1}.spm.extent = 0;
                    job.roi{1}.spm.mask = struct('contrast', {}, 'thresh', {}, 'mtype', {});
                    job.roi{2}.sphere.centre =  [ROI_MS(jROI).X ROI_MS(jROI).Y ROI_MS(jROI).Z];
                    job.roi{2}.sphere.radius = ROI_MS(jROI).fixed_radius;
                    job.roi{2}.sphere.move.fixed = 1;
                    job.roi{3}.sphere.centre = [0 0 0];
                    job.roi{3}.sphere.radius = ROI_MS(jROI).moving_radius;
                    job.roi{3}.sphere.move.global.spm = 1;
                    job.roi{3}.sphere.move.global.mask = 'i2';
                    if Fmask == 0
                        job.expression = 'i3';
                    elseif Fmask == 1
                        job.expression = 'i1&i3';
                    end
                    jobs{jROI} = job;
                    clear job
                end
                % Generate spheres
                switch tmfc.defaults.parallel
                    case 0 % Sequential
                        for jROI = 1:size(ROI_MS,2)
                            tmfc_create_spheres(jobs{jROI});
                        end
                    case 1 % Parallel
                        parfor jROI = 1:size(ROI_MS,2)
                            tmfc_create_spheres(jobs{jROI});
                        end
                end
                % Update waitbar
                elapsed_time = toc(start_time);
                time_per_sub = elapsed_time/count_sub;
                count_sub = count_sub + 1;
                time_remaining = (nSub-iSub)*time_per_sub;
                hms = fix(mod((time_remaining), [0, 3600, 60]) ./ [3600, 60, 1]);
                try
                    waitbar(iSub/nSub, w, [num2str(iSub/nSub*100,'%.f') '%, ' num2str(hms(1),'%02.f') ':' num2str(hms(2),'%02.f') ':' num2str(hms(3),'%02.f') ' [hr:min:sec] remaining']);
                end
                clear SPM jobs
            end
        %-----------------------------------------------------------------
        case 'moving_sphreres_inside_binary_images'
            start_time = tic;
            count_sub = 1;
            %cleanupObj = onCleanup(@unfreeze_after_ctrl_c);
            for iSub = 1:nSub
                SPM = load(tmfc.subjects(iSub).path).SPM;
                for jROI = 1:size(ROI_paths,1)   
                    job.spmmat = {tmfc.subjects(iSub).path};
                    job.name = fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs',tmfc.subjects(iSub).name,ROI_set.ROIs(jROI).name);
                    job.roi{1}.spm.spmmat = {''};
                    job.roi{1}.spm.contrast = length(SPM.xCon);
                    job.roi{1}.spm.conjunction = 1;
                    job.roi{1}.spm.threshdesc = 'none';
                    job.roi{1}.spm.thresh = Fthresh;
                    job.roi{1}.spm.extent = 0;
                    job.roi{1}.spm.mask = struct('contrast', {}, 'thresh', {}, 'mtype', {});
                    job.roi{2}.mask.image = {ROI_set.ROIs(jROI).path};
                    job.roi{2}.mask.threshold = 0.1;
                    job.roi{3}.sphere.centre = [0 0 0];
                    job.roi{3}.sphere.radius = radius_vector(jROI);
                    job.roi{3}.sphere.move.global.spm = 1;
                    job.roi{3}.sphere.move.global.mask = 'i2';
                    if Fmask == 0
                        job.expression = 'i2&i3';
                    elseif Fmask == 1
                        job.expression = 'i1&i2&i3';
                    end
                    jobs{jROI} = job;
                    clear job
                end
                % Generate spheres
                switch tmfc.defaults.parallel
                    case 0 % Sequential
                        for jROI = 1:size(ROI_paths,1)
                            tmfc_create_spheres(jobs{jROI});
                        end
                    case 1 % Parallel
                        parfor jROI = 1:size(ROI_paths,1)
                            tmfc_create_spheres(jobs{jROI});
                        end
                end
                % Update waitbar
                elapsed_time = toc(start_time);
                time_per_sub = elapsed_time/count_sub;
                count_sub = count_sub + 1;
                time_remaining = (nSub-iSub)*time_per_sub;
                hms = fix(mod((time_remaining), [0, 3600, 60]) ./ [3600, 60, 1]);
                try
                    waitbar(iSub/nSub, w, [num2str(iSub/nSub*100,'%.f') '%, ' num2str(hms(1),'%02.f') ':' num2str(hms(2),'%02.f') ':' num2str(hms(3),'%02.f') ' [hr:min:sec] remaining']);
                end
                clear SPM jobs
            end
    end

    try
        close(w);
    end

    % ---------------------------------------------------------------------
    % Calculate ROI size before masking
    w = waitbar(0,'Please wait...','Name','Calculating raw ROI sizes');
    group_mask = spm_vol(group_mask);
    nROI = numel(ROI_set.ROIs);
    for iROI = 1:nROI
        switch ROI_type
            case 'binary_images'
                ROI_mask = spm_vol(ROI_set.ROIs(iROI).path);
                Y = zeros(group_mask.dim(1:3));
                % Loop through slices
                for p = 1:group_mask.dim(3)
                    % Adjust dimensions, orientation, and voxel sizes to group mask
                    B = spm_matrix([0 0 -p 0 0 0 1 1 1]);
                    X = zeros(1,prod(group_mask.dim(1:2)));
                    M = inv(B * inv(group_mask.mat) * ROI_mask.mat);
                    d = spm_slice_vol(ROI_mask, M, group_mask.dim(1:2), 1);
                    d(isnan(d)) = 0;
                    X(1,:) = d(:)';
                    Y(:,:,p) = reshape(X,group_mask.dim(1:2));
                end
                % Raw ROI size (in voxels)
                ROI_set.ROIs(iROI).raw_size = nnz(Y);
            case 'fixed_spheres'
                binary_mask = [];
                binary_mask = spm_data_read(fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs',[ROI_FS(iROI).ROI_name '.nii']),'xyz',XYZ);
                ROI_set.ROIs(iROI).raw_size = nnz(binary_mask);
            otherwise
                for jSub = 1:nSub
                    binary_mask = [];
                    binary_mask = spm_data_read(fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs',['Subject_' num2str(jSub,'%04.f')],[ROI_set.ROIs(iROI).name '.nii']),'xyz',XYZ);
                    sub_size(jSub) = nnz(binary_mask);
                end
                ROI_set.ROIs(iROI).raw_size = min(sub_size);
                clear sub_size
        end
        try
            waitbar(iROI/nROI,w,['ROI No ' num2str(iROI,'%.f')]);
        end
    end

    try
        close(w);
    end

    % ---------------------------------------------------------------------
    % Mask ROI images by the goup mean binary mask
    w = waitbar(0,'Please wait...','Name','Masking ROIs by group mean mask');
    input_images{1,1} = group_mask.fname;

    switch ROI_type
        case 'binary_images'
            for iROI = 1:nROI
                input_images{2,1} = ROI_set.ROIs(iROI).path;
                ROI_mask = ROI_set.ROIs(iROI).path_masked;
                spm_imcalc(input_images,ROI_mask,'(i1>0).*(i2>0)',{0,0,1,2});
                try
                    waitbar(iROI/nROI,w,['ROI No ' num2str(iROI,'%.f')]);
                end
            end
        case 'fixed_spheres'
            for iROI = 1:nROI
                input_images{2,1} = fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs',[ROI_FS(iROI).ROI_name '.nii']);
                ROI_mask = ROI_set.ROIs(iROI).path_masked;
                spm_imcalc(input_images,ROI_mask,'(i1>0).*(i2>0)',{0,0,1,2});
                delete(fullfile(tmfc.project_path,'ROI_sets',ROI_set_name,'Masked_ROIs',[ROI_FS(iROI).ROI_name '.nii']));
                try
                    waitbar(iROI/nROI,w,['ROI No ' num2str(iROI,'%.f')]);
                end
            end
        otherwise
            start_time = tic;
            count_sub = 1;
            %cleanupObj = onCleanup(@unfreeze_after_ctrl_c);
            for iSub = 1:nSub
                switch tmfc.defaults.parallel
                    case 0 % Sequential
                        for jROI = 1:nROI
                            tmfc_mask_moving_spheres(input_images,tmfc,ROI_set_name,iSub,ROI_set,jROI);
                        end
                    case 1 % Parallel
                        parfor jROI = 1:nROI
                            tmfc_mask_moving_spheres(input_images,tmfc,ROI_set_name,iSub,ROI_set,jROI);
                        end
                end
                % Update waitbar
                elapsed_time = toc(start_time);
                time_per_sub = elapsed_time/count_sub;
                count_sub = count_sub + 1;
                time_remaining = (nSub-iSub)*time_per_sub;
                hms = fix(mod((time_remaining), [0, 3600, 60]) ./ [3600, 60, 1]);
                try
                    waitbar(iSub/nSub, w, [num2str(iSub/nSub*100,'%.f') '%, ' num2str(hms(1),'%02.f') ':' num2str(hms(2),'%02.f') ':' num2str(hms(3),'%02.f') ' [hr:min:sec] remaining']);
                end
            end
    end

    try
        close(w)
    end

    % ---------------------------------------------------------------------
    % Calculate ROI size after masking
    w = waitbar(0,'Please wait...','Name','Calculating masked ROI sizes');
    for iROI = 1:nROI
        switch ROI_type
            case 'binary_images'
                binary_mask = [];
                coord = [];
                binary_mask = spm_data_read(ROI_set.ROIs(iROI).path_masked,'xyz',XYZ);
                ROI_set.ROIs(iROI).masked_size = nnz(binary_mask);
                ROI_set.ROIs(iROI).masked_size_percents = 100*ROI_set.ROIs(iROI).masked_size/ROI_set.ROIs(iROI).raw_size;
                % Calculate centroid coordinates
                coord = XYZmm(:,(binary_mask ~= 0));
                ROI_set.ROIs(iROI).X = mean(coord(1,:));
                ROI_set.ROIs(iROI).Y = mean(coord(2,:));
                ROI_set.ROIs(iROI).Z = mean(coord(3,:));
            case 'fixed_spheres'
                binary_mask = [];
                binary_mask = spm_data_read(ROI_set.ROIs(iROI).path_masked,'xyz',XYZ);
                ROI_set.ROIs(iROI).masked_size = nnz(binary_mask);
                ROI_set.ROIs(iROI).masked_size_percents = 100*ROI_set.ROIs(iROI).masked_size/ROI_set.ROIs(iROI).raw_size;
            case 'moving_sphreres_inside_fixed_spheres'
                for jSub = 1:nSub
                    binary_mask = [];
                    binary_mask = spm_data_read(ROI_set.ROIs(iROI).path_masked(jSub).subjects,'xyz',XYZ);
                    sub_size(jSub) = nnz(binary_mask);
                end
                sub_size(isnan(sub_size)) = 0;
                ROI_set.ROIs(iROI).masked_size = min(sub_size);
                ROI_set.ROIs(iROI).masked_size_percents = 100*ROI_set.ROIs(iROI).masked_size/ROI_set.ROIs(iROI).raw_size;
                clear sub_size
            case 'moving_sphreres_inside_binary_images'
                for jSub = 1:nSub
                    binary_mask = [];
                    coord = [];
                    binary_mask = spm_data_read(ROI_set.ROIs(iROI).path_masked(jSub).subjects,'xyz',XYZ);
                    sub_size(jSub) = nnz(binary_mask);
                    coord = XYZmm(:,(binary_mask ~= 0));
                    sub_X(jSub) = mean(coord(1,:));
                    sub_Y(jSub) = mean(coord(2,:));
                    sub_Z(jSub) = mean(coord(3,:));
                end
                sub_size(isnan(sub_size)) = 0;
                ROI_set.ROIs(iROI).masked_size = min(sub_size);
                ROI_set.ROIs(iROI).masked_size_percents = 100*ROI_set.ROIs(iROI).masked_size/ROI_set.ROIs(iROI).raw_size;
                ROI_set.ROIs(iROI).X = mean(sub_X);
                ROI_set.ROIs(iROI).Y = mean(sub_Y);
                ROI_set.ROIs(iROI).Z = mean(sub_Z);
                clear sub_size sub_X sub_Y sub_Z
        end
        if isnan(ROI_set.ROIs(iROI).masked_size_percents)
            ROI_set.ROIs(iROI).masked_size_percents = 0;
        end
        try
            waitbar(iROI/nROI,w,['ROI No ' num2str(iROI,'%.f')]);
        end
    end

    try
        close(w)
    end

    % ---------------------------------------------------------------------
    % Check for empty ROIs
    empty_ROI_list = {};
    empty_ROI_index = 1;
    for iROI = 1:length(ROI_set.ROIs)
        if ROI_set.ROIs(iROI).masked_size_percents == 0
            empty_ROI_list{empty_ROI_index,1} = iROI;
            empty_ROI_list{empty_ROI_index,2} = ROI_set.ROIs(iROI).name;
            empty_ROI_index = empty_ROI_index + 1;
        end
    end

    % ---------------------------------------------------------------------
    % GUI interface for removing heavily cropped ROIs
%     if ~isempty(empty_ROI_list)
%         disp_empty_ROI_list = {};
%         for iROI = 1:size(empty_ROI_list,1)
%             ROI_string = horzcat('No ',num2str(empty_ROI_list{iROI,1}),': ',empty_ROI_list{iROI,2});
%             disp_empty_ROI_list = vertcat(disp_empty_ROI_list, ROI_string);
%         end
% 
%         % Display empty ROIs
%         remove_empty_ROIs_GUI(disp_empty_ROI_list);
% 
%         % If all ROIs are empty
%         if size(empty_ROI_list,1) == length(ROI_set.ROIs)
%             warning('All ROIs are empty. Select different ROIs.');
%             ROI_set = []; cd(swd); return;
%         end
% 
%         % Remove empty ROIs
%         ROI_index = 0;
%         for iROI = 1:size(empty_ROI_list,1)
%             ROI_set.ROIs(empty_ROI_list{iROI,1}-ROI_index) = [];
%             ROI_index = ROI_index +1;
%         end
% 
%         % Ask user to remove heavily cropped ROIs
%         if isempty(ROI_set.ROIs)
%             warning('All ROIs are empty. Select different ROIs.');
%         else
%             ROI_set = remove_cropped_ROIs_GUI(ROI_set);
%         end
%     else
%         ROI_set = remove_cropped_ROIs_GUI(ROI_set);
%     end

    % ---------------------------------------------------------------------
    if ~isfield(ROI_set,'set_name') || ~isfield(ROI_set,'ROIs')
        ROI_set = [];
    end

    cd(swd)

    % ---------------------------------------------------------------------
%     function unfreeze_after_ctrl_c()    
%         try
%             delete(findall(0,'type','figure','Tag', 'tmfc_waitbar'));
%             GUI = guidata(findobj('Tag','TMFC_GUI')); 
%             set([GUI.TMFC_GUI_B1, GUI.TMFC_GUI_B2, GUI.TMFC_GUI_B3, GUI.TMFC_GUI_B4,...
%                GUI.TMFC_GUI_B5a, GUI.TMFC_GUI_B5b, GUI.TMFC_GUI_B6, GUI.TMFC_GUI_B7,...
%                GUI.TMFC_GUI_B8, GUI.TMFC_GUI_B9, GUI.TMFC_GUI_B10, GUI.TMFC_GUI_B11,...
%                GUI.TMFC_GUI_B12a,GUI.TMFC_GUI_B12b,GUI.TMFC_GUI_B13a,GUI.TMFC_GUI_B13b,...
%                GUI.TMFC_GUI_B14a, GUI.TMFC_GUI_B14b], 'Enable', 'on');
%         end
%     end
end

