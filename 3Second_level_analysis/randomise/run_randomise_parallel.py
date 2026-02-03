import glob
import os
import subprocess
from scipy.stats import t
from concurrent.futures import ProcessPoolExecutor, as_completed
import nibabel as nib

root_dir = '/data/p_02290/Tax_Them_Scans/Derivatives/Phil-stats/second_level/correctTrials_HRFcanon_smooth5mm_dur4_RTmod_motParam6_FD09/YA/4D_niftis'
outdir = '/data/p_02290/Tax_Them_Scans/Derivatives/Phil-stats/second_level/correctTrials_HRFcanon_smooth5mm_dur4_RTmod_motParam6_FD09/YA/FSL_randomise'
explicit_mask_path = '/data/p_02290/Tax_Them_Scans/ROI_masks/rgray_matter_mask_bin.nii'
n_perms = 10000
n_jobs = 40  # max number of CPU cores

con_names = glob.glob(os.path.join(root_dir, f"*.nii"))

def run_randomise(con_nifti_4D):

    con_name = os.path.splitext(os.path.basename(con_nifti_4D))[0]
    curr_outdir = os.path.join(outdir, con_name)
    os.makedirs(curr_outdir, exist_ok=True)
    out_path = os.path.join(curr_outdir, con_name)

    # get number of subjects (number of images in 4th dimension)
    img = nib.load(con_nifti_4D)  # Load only header
    shape = img.shape
    n_subs = shape[3]

    # TFCE
    command_TFCE = [
        "randomise", "-i", con_nifti_4D,
        "-o", out_path,
        "-1",
        "-m", explicit_mask_path,
        "-n", str(n_perms),
        "-T"
    ]
    print(f"[{con_name}] Running TFCE: {' '.join(command_TFCE)}")
    subprocess.run(command_TFCE, check=True)

    # Cluster-based thresholding
    p_thresh = 0.001
    t_thresh = t.ppf(1 - p_thresh, df=n_subs - 1)
    command_clustercorr = [
        "randomise", "-i", con_nifti_4D,
        "-o", out_path,
        "-1",
        "-m", explicit_mask_path,
        "-n", str(n_perms),
        "-c", str(t_thresh)
    ]
    print(f"[{con_name}] Running cluster-based thresholding: {' '.join(command_clustercorr)}")
    subprocess.run(command_clustercorr, check=True)

    return con_name

if __name__ == '__main__':
    with ProcessPoolExecutor(max_workers=n_jobs) as executor:
        futures = [executor.submit(run_randomise, con) for con in con_names]
        for future in as_completed(futures):
            try:
                result = future.result()
                print(f"[{result}] Completed successfully.")
            except Exception as e:
                print(f"Error running {con_names[futures.index(future)]}: {e}")

    print("All jobs finished!")
