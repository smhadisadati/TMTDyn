---
venue: RAL
year: 2022
repo: smhadisadati__TMTDyn
url: https://github.com/smhadisadati/TMTDyn
commit: d4b5ef0
paper: "TMTDyn: A Matlab package for modeling and control of hybrid rigid-continuum robots based on discretized lumped systems and reduced-order models (IJRR 2020, cited by the README; the RAL 2022 paper is not named in the repo)"
languages: MATLAB (generated m-files; C/C++ only in bundled SUNDIALS/IGES/codegen helpers), run in GNU Octave 9.4
ros: none
upstream_docker: none
replication_files: Dockerfile, .dockerignore, docker/run_demo.m, docker/octave_compat/smooth.m
base_image: gnuoctave/octave:9.4.0
gpu_required: "no"
data: bundled (exp/NoLoad.mat motion-capture and pressure data; authors' saved EOMs and results)
demo: exp1_SRL (STIFF-FLOP, 3 series rigid links x 6 DOF, NoLoad case) - static equilibrium + Radau IIA dynamic simulation with the bundled generated EOMs, tip error vs. experiment and vs. the authors' saved MATLAB run
run_command: docker build --progress=plain -t osrr/smhadisadati__tmtdyn:demo . && docker run --rm --name osrr_tmtdyn --cpus=3 -e NVIDIA_VISIBLE_DEVICES=void osrr/smhadisadati__tmtdyn:demo
result: partial
result_detail: "exp1_SRL t=7-10 s in Octave: equilibrium residual 4.8e-14, tip error vs. mocap Err_abs 1.294 mm (authors' MATLAB run, same window: 1.296 mm), tip trajectory within 0.37 mm (mean 0.07 mm) of authors' run; 14.5 min CPU; symbolic EOM derivation (MATLAB Symbolic Toolbox/Coder) and full 47.65 s window / exps 2-6 not run"
fixes: Octave replacement for Curve Fitting Toolbox smooth(); DSL front end and symbolic derivation bypassed - numeric pipeline (pipeline.m/equil.m/dyn_sim.m/post_proc.m) replayed in docker/run_demo.m with the bundled generated EOM m-files; fsolve via optimset instead of optimoptions (levenberg-marquardt); n_l=3 to match the bundled 'exp1_SRL (2n_l)' EOMs (script says 2); Octave 9.4 base because Ubuntu 22.04 Octave 6.4 cannot create headless figures (ft_text_renderer bounding box error)
image_size: 4.36 GB
build_minutes: 1
work_minutes: 70
date: "2026-12-17"
---

## Summary

TMTDyn is a MATLAB package for modelling hybrid rigid-continuum robots. A method-chained DSL (`hll/`) describes the robot. `tmtdyn/tmt_eom_derive.m` derives the TMT equations of motion with the MATLAB Symbolic Math Toolbox and exports them with `matlabFunction`, or as MATLAB Coder mex files. `hll/pipeline.m` then solves the static equilibrium, integrates the dynamics, animates the robot and compares the tip with motion-capture data. The six examples model the STIFF-FLOP pneumatic manipulator.

The symbolic front end needs commercial MATLAB toolboxes, so it was not run. The repository does ship the generated EOM m-files for every example (`eom - expN_...`) and the authors' saved results (`results/expN_...`). The container runs the numeric half of the pipeline in GNU Octave 9.4 for exp1_SRL: experimental data, equilibrium, Radau IIA dynamics, tip error. It also compares the result with the authors' saved MATLAB run. Over t = 7-10 s, the first pressure step, the Octave tip trajectory stays within 0.37 mm of the authors' run (mean 0.07 mm). The tip error against the mocap data is 1.294 mm, against 1.296 mm for the authors' run over the same window. The result is partial because the derivation, the full 47.65 s window and examples 2-6 were not reproduced.

## Repository

- Single commit `d4b5ef0` (2023-07-24, "Updated Licence"). MATLAB code, no tests, no Docker files.
- `exp1_SRL.m` ... `exp6_ROM_spline.m` are DSL scripts. `sample_exp_data.m` loads `exp/*.mat`.
- `eom - exp1_SRL (2n_l)/` holds the generated `EOM.m`, `EOM_eq.m`, `massF1-4.m` (up to 277 kB each), `sprdmpF*.m`, `loadsF1.m`, `rjtipF.m` and `nqF.m`, plus Windows `.mexw64` files. These EOMs have 18 states and use `l_s/3`, so they were derived for **3** links. The script sets `n_l = 2`, and the folder name says "2n_l". The authors' saved `results_sys.mat` also has `user_pars.n_l = 3`.
- `results/exp1_SRL (2n_l)/Err.txt` records the authors' full run: Err_abs 2.5723e-3 m, Err_std 3.0698e-3 m, Err_norm 4.40 %. `results_sys.mat` (MAT v5, loads in Octave) holds `t_all`, `z_all` (4767x36), `rjtip_all` and `par` (`dyn` = generate_mex, solver radau, t = 7 -> 54.65 s, 100 Hz).

## Steps

1. Read the README, the DSL classes, `pipeline.m`, `equil.m`, `dyn_sim.m`, `post_proc.m` and the generated EOM files. The DSL depends on overloaded `subsref` with `builtin('subsref')` chaining and on `syms`, `symengine`, `matlabFunction` and `codegen`. The pipeline also uses `optimoptions`, `VideoWriter` and `smooth`. Porting the symbolic derivation to Octave's `symbolic` package was judged out of scope. The generated EOM m-files are plain numeric code and work in Octave.
2. Wrote `docker/run_demo.m`. It follows `pipeline.m` for exp1_SRL (case 1, NoLoad), using the same parameters, `sample_exp_data`, and `fsolve` on `EOM_eq` at t = 7 s. Dynamics run through `tmtdyn/radau/radau_edit.m` on `EOM` with RelTol 1e-3, AbsTol 1e-4 and 100 Hz output, as the authors did. The tip comes from `rjtipF`, and the error metric is the one in `post_proc.m`. The script also checks the parameter vector and the conditioned data against the authors' saved `par`. `docker/octave_compat/smooth.m` reimplements `smooth(x, span, 'moving')`.
3. Ran a probe in the `gnuoctave/octave:9.4.0` image with t_final 8. It passed: 1 simulated second took 222 s, and the tip stayed within 0.375 mm of the authors' run.
4. Tried an `ubuntu:22.04` base with apt Octave 6.4, which failed headless: `error: __go_axes__: ft_text_renderer: invalid bounding box, cannot render` in `sample_exp_data` (subplot). Adding `fonts-dejavu-core` did not help, so I switched to `gnuoctave/octave:9.4.0`, which runs as the image's uid 1000 user.
5. Timing: one `EOM` call takes about 58 ms interpreted (massF4 13 ms, massF3 10 ms). Radau with a numerical Jacobian needs about 4-5 min per simulated second, so the full 47.65 s window would take around 3.5 h. The default window was set to 7 -> 10 s, which covers the first pressure step, and `TMTDYN_T_FINAL` selects longer windows. A 7 -> 20 s run was started in parallel and stopped to stay within the time box.
6. Built and ran the final image (`--cpus=3`, `-e NVIDIA_VISIBLE_DEVICES=void`, no GPU). Builds are single-stage with no compilation, so the `-j3` cap did not apply.

## Result

```
exp. data...
[demo] parameter vector matches authors' run: max |diff| = 0
[demo] conditioned exp. data matches authors' run: max |diff| tip_pos = 1.39e-17 m, p = 4.37e-11 Pa
[demo] equilibrium at t = 7 s: exitflag 1, |residual| = 4.79e-14, max|q| = 0.000744 (2.5 s)
[demo] dynamic simulation 7 -> 10 s (301 output samples)
[demo] radau finished: 302 samples in 868.7 s
[demo] tip error vs. experiment: Err_abs = 1.2941e-03 m, Err_std = 8.5217e-04 m, Err_norm = 2.2122 %
[demo] authors' saved run (MATLAB, same window): Err_abs = 1.2955e-03 m, Err_std = 8.5677e-04 m (full run in Err.txt: 2.5723e-03 m)
[demo] Octave vs. authors' tip trajectory: mean 7.179e-05 m, max 3.753e-04 m
[demo] final tip position: sim [0.0001 -0.0109 0.0593] m, exp [0.0000 -0.0095 0.0596] m
[demo] RESULT: PASS (Err_abs 1.294e-03 m, Err_norm 2.21 %, max deviation from authors' run 3.75e-04 m)
real 14m34s
```

The script also writes `tip_trajectory.txt` and `tip_compare.png` (mocap vs. simulated tip x/y/z) to `TMTDYN_OUT`.

## How to reproduce

```bash
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/smhadisadati__TMTDyn.git
cd smhadisadati__TMTDyn
docker build -t tmtdyn:demo .
docker run --rm tmtdyn:demo                       # t = 7 -> 10 s, ~15 min on one core
mkdir -p out && docker run --rm -e TMTDYN_T_FINAL=54.65 -e TMTDYN_OUT=/out -v "$PWD/out":/out tmtdyn:demo   # authors' full window, several hours
```

## Limitations / notes

- Not replicated: the DSL front end and symbolic EOM derivation (MATLAB Symbolic Math Toolbox, MATLAB Coder mex, Curve Fitting Toolbox), animation and video, SUNDIALS solvers, and examples 2-6. Those examples ship the same kind of EOM folders, so `run_demo.m` could be adapted to them.
- The demo covers 3 s of the authors' 47.65 s run. Speed is the limit, not correctness: the generated m-files run interpreted in Octave, while the authors used MATLAB Coder mex.
- Initial state: `fsolve` here converged to a gravity-loaded equilibrium (max |q| 7.4e-4). The authors' saved run starts from z = 2e-6, which is the eps initial guess and suggests their equilibrium step left it unchanged. This start-up difference is the likely source of the 0.375 mm maximum deviation, which already occurs within the first simulated second (a 7-8 s probe run gives the same maximum); the mean deviation over 7-10 s is 0.07 mm.
- Upstream inconsistency: `exp1_SRL.m` sets `n_l = 2`, but the bundled EOMs and the authors' results use 3 links.
- Octave's `fsolve` uses its trust-region dogleg method; the authors used `levenberg-marquardt` through `optimoptions`.

## Reviewer note (2026-12-17)

Checked in the source and logs:
- The default run's log ends with `[demo] RESULT: PASS (Err_abs 1.294e-03 m, Err_norm 2.21 %, max deviation from authors' run 3.75e-04 m)`. The parameter vector matches the authors' run exactly, and the equilibrium residual is 4.79e-14.
- On the link count: exp1_SRL.m:12 sets `n_l = 2`, while the bundled `eom - exp1_SRL (2n_l)/EOM.m:13` allocates 18x18 matrices. Confirmed as 3 links: `eom - exp1_SRL (2n_l)/user_pars.mat` has `n_l = 3`, `rjtipF.m:31` uses `l_s_/3`, and the authors' `results/exp1_SRL (2n_l)/results_sys.mat` has `par.nq = 18` and `par.user_pars.n_l = 3` (exp1_SRL.m:78 copies `n_l` into `user_pars.n_l`). The folder suffix does not appear to be the link count: the saved runs of exp2_EBR (3n_l) and exp3_EBA (4n_l) also have `user_pars.n_l = 3` and 18 states.
- On the initial state: the authors' saved `par.equil` is 0, and `tmtdyn/equil.m:15` returns immediately in that case, so their dynamic run starts from the initial guess (first row of `z_all`: max |z| = 2e-6). The demo runs the equilibrium step (max |q| = 7.4e-4).
- The bundled EOMs ship Windows-only .mexw64 files plus the .m versions; Octave runs the .m versions.
- The log of the longer 7–20 s run shows it was started; it was stopped before the end.

The result stays partial: the symbolic EOM derivation (MATLAB Symbolic Toolbox) was not run, only a 3 s window of example 1 was simulated, and the comparison is with the authors' saved run rather than with the paper's figures.
