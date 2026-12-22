function D = calculateDirectEstimators(total_length_vect,polyline_count_vect,circle_area_vect)

    valid_idx = ~isnan(circle_area_vect) & circle_area_vect > 0;

    D.valid_idx = valid_idx;

    D.P21_direct_vect = NaN(size(total_length_vect));
    D.P20_apparent_vect = NaN(size(polyline_count_vect));

    D.P21_direct_vect(valid_idx) = ...
        total_length_vect(valid_idx)./circle_area_vect(valid_idx);

    D.P20_apparent_vect(valid_idx) = ...
        polyline_count_vect(valid_idx)./circle_area_vect(valid_idx);

    D.P21_direct_mean = mean(D.P21_direct_vect(valid_idx),'omitnan');
    D.P20_apparent_mean = mean(D.P20_apparent_vect(valid_idx),'omitnan');

    D.P21_direct_std = std(D.P21_direct_vect(valid_idx),'omitnan');
    D.P20_apparent_std = std(D.P20_apparent_vect(valid_idx),'omitnan');

end