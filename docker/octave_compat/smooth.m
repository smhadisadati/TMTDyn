function y = smooth (x, span, method)
% Minimal Octave replacement for the Curve Fitting Toolbox smooth(x, span, 'moving').
% Centred moving average; an even span is reduced by one and the window
% shrinks symmetrically near both ends, as in MATLAB.
  if nargin < 2 || isempty (span)
    span = 5;
  end
  if nargin >= 3 && ! strcmpi (method, "moving")
    error ("smooth: only the 'moving' method is implemented");
  end
  x = x(:);
  n = numel (x);
  span = min (span, n);
  if mod (span, 2) == 0
    span = span - 1;
  end
  h = (span - 1) / 2;
  y = zeros (n, 1);
  for i = 1:n
    k = min ([h, i - 1, n - i]);
    y(i) = mean (x(i-k:i+k));
  end
end
