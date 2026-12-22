function M = calculateMauldonEstimators(intensity_vect,density_vect,R,circle_full_vect)

    full_idx = circle_full_vect & ~isnan(intensity_vect) & ~isnan(density_vect);

    M.full_idx = full_idx;
    M.n_full_circles = sum(full_idx);

    M.P21_vect = NaN(size(intensity_vect));
    M.P20_vect = NaN(size(density_vect));
    M.traceLength_vect = NaN(size(intensity_vect));

    M.P21_vect(full_idx) = intensity_vect(full_idx)/(4*R);
    M.P20_vect(full_idx) = density_vect(full_idx)/(2*pi*R^2);

    validTL = full_idx & density_vect > 0;
    M.traceLength_vect(validTL) = ...
        (intensity_vect(validTL).*pi*R)./(2*density_vect(validTL));

    M.P21_mean = mean(M.P21_vect(full_idx),'omitnan');
    M.P20_mean = mean(M.P20_vect(full_idx),'omitnan');
       % Mean trace length: ratio of the summed counts (Mauldon et al. 2001, Eq. 25),
    % not the mean of the per-circle ratios
    n_sum = sum(intensity_vect(full_idx));
    m_sum = sum(density_vect(full_idx));
    if m_sum > 0
        M.traceLength_mean = (pi*R/2) * n_sum / m_sum;
    else
        M.traceLength_mean = NaN;
    end

    M.P21_std = std(M.P21_vect(full_idx),'omitnan');
    M.P20_std = std(M.P20_vect(full_idx),'omitnan');

end