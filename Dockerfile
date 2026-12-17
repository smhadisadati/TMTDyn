# TMTDyn (Sadati et al.) - headless GNU Octave demo, CPU only.
#
# Replays the STIFF-FLOP Series-Rigid-Link example (exp1_SRL, experiment case 1
# "NoLoad", 3 links x 6 DOF) with the equations of motion that TMTDyn generated
# and that ship in "eom - exp1_SRL (2n_l)": static equilibrium (fsolve on EOM_eq.m),
# dynamic simulation with the bundled Radau IIA solver (tmtdyn/radau/radau_edit.m)
# on EOM.m, tip error against the motion-capture data (post_proc.m metric) and a
# comparison with the authors' saved MATLAB run (results/exp1_SRL (2n_l)).
# The symbolic derivation itself (hll/ DSL + tmtdyn/tmt_eom_derive.m) needs the
# MATLAB Symbolic Math Toolbox / MATLAB Coder and is not run.
#
# Build (from the repository root):
#   docker build -t tmtdyn:demo .
# Run the demo (prints "[demo] RESULT: PASS|FAIL", exit code 0|1):
#   docker run --rm tmtdyn:demo
# The default window simulates t = 7 -> 10 s of the experiment (first pressure step,
# ~15 min on one CPU core: the generated EOM m-files are interpreted, ~60 ms per call).
# Options:
#   -e TMTDYN_T_FINAL=54.65   the authors' full window (t = 7 -> 54.65 s, several hours)
#   -e TMTDYN_OUT=/out -v "$PWD/out":/out   keep tip_trajectory.txt and tip_compare.png
# Official GNU Octave 9.4 image (Ubuntu 24.04, includes gnuplot); Octave 6.4 from
# Ubuntu 22.04 apt cannot create the (invisible) figures of sample_exp_data.m headless.
FROM gnuoctave/octave:9.4.0

WORKDIR /opt/TMTDyn
COPY --chown=1000:1000 . /opt/TMTDyn

# non-root user "ubuntu" (uid 1000) that ships with the base image
USER 1000
CMD ["octave-cli", "docker/run_demo.m"]
