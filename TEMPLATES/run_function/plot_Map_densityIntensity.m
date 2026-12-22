function plot_Map_densityIntensity(xw,yw,M,D)

    nY = length(unique(yw));
    nX = length(unique(xw));

    %% Discrete classification colour map: green to red
    class_cmap = [
        0.00 0.60 0.00 ;   % 1 Very low - green
        0.50 0.80 0.00 ;   % 2 Low
        1.00 1.00 0.00 ;   % 3 Moderate - yellow
        1.00 0.50 0.00 ;   % 4 High - orange
        1.00 0.00 0.00 ];  % 5 Very high - red

    %% 1-Intensity map (P21) - Mauldon estimator
    figure()
    colormap(flipud(hot))

    intensity__estimator_vect = M.P21_vect;
    intensity__estimator_mat = reshape(intensity__estimator_vect,[nY, nX]);

    h1 = imagesc(xw,yw,intensity__estimator_mat,'CDataMapping','scaled');
    colorbar
    title('Intensity map (P21) - Mauldon estimator')
    set(gca,'YDir','normal')
    set(h1, 'AlphaData', ~isnan(intensity__estimator_mat));
    axis equal

    %% 1b-Classified Intensity map (P21) - Mauldon estimator
    [mauldonP21_class_vect, mauldonP21_edges] = classifyPercentiles(intensity__estimator_vect);
    mauldonP21_class_mat = reshape(mauldonP21_class_vect,[nY, nX]);

    figure()
    h1c = imagesc(xw,yw,mauldonP21_class_mat);
    title('Classified intensity map (P21) - Mauldon estimator')
    set(gca,'YDir','normal')
    set(h1c, 'AlphaData', ~isnan(mauldonP21_class_mat));
    axis equal
    colormap(class_cmap)
    caxis([0.5 5.5])

    cb = colorbar;
    cb.Ticks = 1:5;
    cb.TickLabels = makeClassLabels(mauldonP21_edges);

    %% 2-Density map (P20) - Mauldon estimator
    figure()
    colormap(flipud(hot))

    density__estimator_vect = M.P20_vect;
    density__estimator_mat = reshape(density__estimator_vect,[nY, nX]);

    h2 = imagesc(xw,yw,density__estimator_mat,'CDataMapping','scaled');
    colorbar
    title('Density map (P20) - Mauldon estimator')
    set(gca,'YDir','normal')
    set(h2, 'AlphaData', ~isnan(density__estimator_mat));
    axis equal

    %% 3-Trace length estimator map plot
    figure()
    colormap(flipud(hot))

    tracelength__estimator_vect = M.traceLength_vect;
    tracelength__estimator_mat = reshape(tracelength__estimator_vect,[nY, nX]);

    h3 = imagesc(xw,yw,tracelength__estimator_mat,'CDataMapping','scaled');
    colorbar
    title('Trace length map - Mauldon estimator')
    set(gca,'YDir','normal')
    set(h3, 'AlphaData', ~isnan(tracelength__estimator_mat));
    axis equal

    %% 4-Intensity map (P21) - Scan window / direct method
    figure()
    colormap(flipud(hot))

    totalTraceLength_vect = D.P21_direct_vect;
    totalTraceLength_mat = reshape(totalTraceLength_vect,[nY, nX]);

    h4 = imagesc(xw,yw,totalTraceLength_mat,'CDataMapping','scaled');
    colorbar
    title('Intensity map (P21) - Scan window')
    set(gca,'YDir','normal')
    set(h4, 'AlphaData', ~isnan(totalTraceLength_mat));
    axis equal

    %% 4b-Classified Intensity map (P21) - Scan window / direct method
    [directP21_class_vect, directP21_edges] = classifyPercentiles(totalTraceLength_vect);
    directP21_class_mat = reshape(directP21_class_vect,[nY, nX]);

    figure()
    h4c = imagesc(xw,yw,directP21_class_mat);
    title('Classified intensity map (P21) - Scan window')
    set(gca,'YDir','normal')
    set(h4c, 'AlphaData', ~isnan(directP21_class_mat));
    axis equal
    colormap(class_cmap)
    caxis([0.5 5.5])

    cb = colorbar;
    cb.Ticks = 1:5;
    cb.TickLabels = makeClassLabels(directP21_edges);

    %% 5-Apparent density (polyline count)
    figure()
    colormap(flipud(hot))

    apparentDensity_vect = D.P20_apparent_vect;
    apparentDensity_mat = reshape(apparentDensity_vect,[nY, nX]);

    h5 = imagesc(xw,yw,apparentDensity_mat,'CDataMapping','scaled');
    colorbar
    title('Apparent Density map (P20) - Scan window')
    set(gca,'YDir','normal')
    set(h5, 'AlphaData', ~isnan(apparentDensity_mat));
    axis equal

    %% Export CSV
    T = table(intensity__estimator_vect(:), density__estimator_vect(:), ...
              tracelength__estimator_vect(:), totalTraceLength_vect(:), ...
              apparentDensity_vect(:), D.circle_area_vect(:), M.circle_full_vect(:), ...
              mauldonP21_class_vect(:), directP21_class_vect(:), ...
              'VariableNames', {'Intensity','Density','TraceLength', ...
                                'Intensity-method2', 'ApparentDensity', ...
                                'CircleArea', 'FullCircle', ...
                                'MauldonP21_Class', 'DirectP21_Class'});
    writetable(T,'circular_scanline_results.csv');

    disp('CSV file "circular_scanline_results.csv" exported successfully.');
    
              %% Export all figures as JPEG at 900 DPI
  % figHandles = findall(0, 'Type', 'figure');  % Find all open figures
 % for k = 1:length(figHandles)
     %   figName = sprintf('figure_%d', k);   % Name each figure sequentially
      %  print(figHandles(k), figName, '-djpeg', '-r600');
  %end
  %disp('All figures exported as JPEG at 600 DPI.');

end


function [class_vect, edges] = classifyPercentiles(value_vect)

    class_vect = NaN(size(value_vect));

    valid = ~isnan(value_vect);

    if sum(valid) < 2
        edges = [NaN NaN NaN NaN];
        return
    end

    values = value_vect(valid);

    edges = prctile(values,[20 40 60 80]);

    class_vect(valid & value_vect <= edges(1)) = 1;
    class_vect(valid & value_vect > edges(1) & value_vect <= edges(2)) = 2;
    class_vect(valid & value_vect > edges(2) & value_vect <= edges(3)) = 3;
    class_vect(valid & value_vect > edges(3) & value_vect <= edges(4)) = 4;
    class_vect(valid & value_vect > edges(4)) = 5;

end


function labels = makeClassLabels(edges)

    if any(isnan(edges))
        labels = {'1','2','3','4','5'};
        return
    end

    labels = {
        sprintf('Very low: <= %.3f', edges(1))
        sprintf('Low: %.3f - %.3f', edges(1), edges(2))
        sprintf('Moderate: %.3f - %.3f', edges(2), edges(3))
        sprintf('High: %.3f - %.3f', edges(3), edges(4))
        sprintf('Very high: > %.3f', edges(4))
    };

end