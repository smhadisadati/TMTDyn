% TMTDyn exp1_SRL headless demo for GNU Octave.
%
% Replays the numeric part of the TMTDyn pipeline (hll/pipeline.m) for the
% STIFF-FLOP Series-Rigid-Link example (exp1_SRL.m, experiment case 1,
% "NoLoad") using the equations of motion that TMTDyn generated with the
% MATLAB Symbolic Math Toolbox and that ship with the repository in
% "eom - exp1_SRL (2n_l)" (3 links x 6 DOF = 18 states).
%   1. load and condition the experimental data (sample_exp_data.m)
%   2. static equilibrium with fsolve on EOM_eq.m      (pipeline: equil.m)
%   3. dynamic simulation with the bundled Radau IIA solver on EOM.m
%      (pipeline: dyn_sim.m, solver 'radau')
%   4. tip position from rjtipF.m and the error metric of post_proc.m
%   5. comparison with the authors' saved results (results/.../Err.txt and
%      results_sys.mat)
% Run from the repository root:  octave-cli docker/run_demo.m
% Environment: TMTDYN_T_FINAL (default 10; the authors' run ends at 54.65),
%              TMTDYN_OUT (output dir, default: a new temporary directory).

1;
repo = pwd ();
eom_dir = fullfile (repo, "eom - exp1_SRL (2n_l)");
ref_dir = fullfile (repo, "results", "exp1_SRL (2n_l)");
addpath (fullfile (repo, "docker", "octave_compat"));
addpath (fullfile (repo, "tmtdyn", "radau"));
addpath (repo);
addpath (eom_dir);
warning ("off", "all");
set (0, "defaultfigurevisible", "off");

out_dir = getenv ("TMTDYN_OUT");
if isempty (out_dir)
  out_dir = tempname ();
end
if ! exist (out_dir, "dir")
  mkdir (out_dir);
end
t_final = str2double (getenv ("TMTDYN_T_FINAL"));
if isnan (t_final)
  t_final = 10;
end

%% parameters (exp1_SRL.m)
n_l = 3;  % the bundled EOM files were derived for 3 links (l_s/3, 18 states)
l_s = 44e-3; r_s1 = 4.5e-3; r_s2 = 12.5e-3; r_p1 = 2.5e-3; r_p2 = 3e-3;
r_t = 0.2e-3; gamma_ = pi / 2 - acos (1 - r_t ^ 2 / 2 / r_p2 ^ 2);
r_o = 8.5e-3;
m_f = 13.47e-3; l_f = 14.5e-3; r_f = 7.5e-3;
g_x = 0; g_y = 0; g_z = 9.81;
sigma_s = 1.4 * 1300; E_s = 120e3; mu_pow = 1;
mu_x = 1e-1; mu_y = 1e-1; mu_z = 1e-1; mu_xx = 1e-3; mu_yy = 1e-3; mu_zz = 1e-3;
var_vals = [sigma_s, E_s, r_s1, r_s2, l_s, mu_x, mu_y, mu_z, mu_xx, mu_yy, ...
            mu_zz, mu_pow, g_x, g_y, g_z, m_f, l_f, r_f, r_p1, r_o, gamma_, zeros(1, 12), 1];

%% experimental data (case 1: pressure actuation, no external load)
cd (repo);
[p, tip_pos, tip_RQ, f_ex, t_exp, t_exp_equil] = sample_exp_data (var_vals, 1);
close all;
user_pars = struct ("p", p, "tip_pos", tip_pos, "tip_RQ", tip_RQ, "f_ex", f_ex, "n_l", n_l);

ref = load (fullfile (ref_dir, "results_sys.mat"), "t_all", "z_all", "rjtip_all", "par");
printf ("[demo] parameter vector matches authors' run: max |diff| = %.3g\n", ...
        max (abs (ref.par.var - var_vals)));
printf ("[demo] conditioned exp. data matches authors' run: max |diff| tip_pos = %.3g m, p = %.3g Pa\n", ...
        max (abs (ref.par.user_pars.tip_pos(:) - tip_pos(:))), max (abs (ref.par.user_pars.p(:) - p(:))));

%% static equilibrium at t_init (pipeline.m / equil.m)
global par_mex
t_init = t_exp(1);
par_mex = struct ("var", var_vals, "user_pars", user_pars, "t_equil_i", t_init);
[nq, nlambda, ngamma, qf0] = nqF (var_vals);
eps_ic = 1e-6;
z0 = [eps_ic + double(qf0), eps_ic * ones(1, nlambda + ngamma), zeros(1, nq + nlambda + ngamma)];
tic;
[z_eq, fval, exitflag] = fsolve (@EOM_eq, z0(1:end/2), optimset ("MaxIter", 1e3, "MaxFunEvals", 1e4));
printf ("[demo] equilibrium at t = %g s: exitflag %d, |residual| = %.3g, max|q| = %.3g (%.1f s)\n", ...
        t_init, exitflag, norm (fval), max (abs (z_eq)), toc);

%% dynamic simulation (dyn_sim.m, solver 'radau')
z0 = [z_eq, 0 * z_eq];
z0 = [eps_ic + z0(1:end/2), z0(1+end/2:end)];
stepT = 1 / 100;  % results_sample_rate(1e2)
tspan = t_init:stepT:t_final;
options = struct ("nAlgVars", nlambda + ngamma, "RelTol", 1e-3, "AbsTol", 1e-4, ...
                  "InitialStep", 1e-23, "t_rep", 1);
printf ("[demo] dynamic simulation %g -> %g s (%d output samples)\n", t_init, t_final, numel (tspan));
tic;
[t, z] = radau_edit (@EOM, tspan, z0', par_mex, options);
sim_time = toc;
printf ("[demo] radau finished: %d samples in %.1f s\n", numel (t), sim_time);

%% tip position and error (post_proc.m)
n = numel (t);
tip_sim = zeros (n, 3);
err_abs = zeros (n, 1);
for i = 1:n
  [zi, pm] = dyn_mid_step (t(i), z(i,:)', par_mex);
  rj = rjtipF (pm.var, zi, 0, 0, 0);
  tip_sim(i,:) = rj(end, 4:6);
  step = floor (t(i) / 0.05);
  e = tip_pos(step, 2:4) - tip_sim(i,:);
  err_abs(i) = sqrt (e * e');
end
Err_abs = mean (err_abs);
Err_std = std (err_abs);
Err_norm = Err_abs / (var_vals(5) + var_vals(17)) * 100;
printf ("[demo] tip error vs. experiment: Err_abs = %.4e m, Err_std = %.4e m, Err_norm = %.4f %%\n", ...
        Err_abs, Err_std, Err_norm);

% authors' run over the same time window
ref_t = ref.t_all(:);
keep = ref_t <= t(end) + 1e-9;
ref_tip = squeeze (ref.rjtip_all(end, 4:6, keep))';
ref_err = zeros (sum (keep), 1);
kt = ref_t(keep);
for i = 1:numel (kt)
  e = tip_pos(floor (kt(i) / 0.05), 2:4) - ref_tip(i,:);
  ref_err(i) = sqrt (e * e');
end
printf ("[demo] authors' saved run (MATLAB, same window): Err_abs = %.4e m, Err_std = %.4e m (full run in Err.txt: 2.5723e-03 m)\n", ...
        mean (ref_err), std (ref_err));
m = min (numel (kt), n);
dtip = sqrt (sum ((tip_sim(1:m,:) - ref_tip(1:m,:)) .^ 2, 2));
printf ("[demo] Octave vs. authors' tip trajectory: mean %.3e m, max %.3e m\n", mean (dtip), max (dtip));
printf ("[demo] final tip position: sim [%.4f %.4f %.4f] m, exp [%.4f %.4f %.4f] m\n", ...
        tip_sim(end,:), tip_pos(floor (t(end) / 0.05), 2:4));

save ("-text", fullfile (out_dir, "tip_trajectory.txt"), "t", "tip_sim");
try
  graphics_toolkit ("gnuplot");
  h = figure ("visible", "off");
  plot (tip_pos(:,1), tip_pos(:,2:4), "--", t, tip_sim, "-", "LineWidth", 2);
  legend ("x_{exp}", "y_{exp}", "z_{exp}", "x_{sim}", "y_{sim}", "z_{sim}");
  xlabel ("t [s]"); ylabel ("tip position [m]"); title ("TMTDyn exp1\\_SRL (Octave)");
  print (h, fullfile (out_dir, "tip_compare.png"), "-dpng");
  close (h);
catch err
  printf ("[demo] plot skipped: %s\n", err.message);
end
printf ("[demo] outputs in %s\n", out_dir);

ok = all (isfinite (tip_sim(:))) && t(end) >= t_final - 1e-6 && Err_norm < 10 && max (dtip) < 5e-3;
if ok
  printf ("[demo] RESULT: PASS (Err_abs %.3e m, Err_norm %.2f %%, max deviation from authors' run %.2e m)\n", ...
          Err_abs, Err_norm, max (dtip));
else
  printf ("[demo] RESULT: FAIL\n");
  exit (1);
end
