function [frequency, spacing_real, THETA] = parallelLinearScanline(nodes, info_scanline)

    [vector]  = nodes2vector(nodes);
    
    %% User info
    prompt = 'Automatic scanline estimation? \n -- 0:automatic \n -- 1:click 2 points  \n -- 2:1point and 1 orientation \n';
    autoScanline_bool = input(prompt);   
    [best_scanline] = scanlineSelection(autoScanline_bool, nodes, info_scanline.nbScan);     
        
    Xsl = best_scanline.Xsl;
    Ysl = best_scanline.Ysl;
    Xb  = best_scanline.Xb;
    Yb  = best_scanline.Yb;
    
    %% Ask for scanlines infos
    prompt_dX   = 'Shift dX ? :\n';
    scanline_info.dX          = input(prompt_dX);
    prompt_dY   = 'Shift dY ? :\n';
    scanline_info.dY    = input(prompt_dY);
    prompt_shift   = 'Number of parallel scanlines ? :\n';
    scanline_info.shift_nb    = input(prompt_shift);
    
    deltaX = scanline_info.dX;
    deltaY = scanline_info.dY;
    

    %% Plot scanlines
    figure(1);
    clf;
    hold on  
    axis equal
    plot_nodes(nodes);
    plot(Xsl{1},Ysl{1},'k--','LineWidth',1)
    
    XYi = [];
    for i=1:length(nodes.iD)
        [xi,yi] = polyxpoly(nodes.x{i}, nodes.y{i}, Xsl{1},Ysl{1});
        plot(xi,yi,'rx')
        XYi = [XYi; xi yi]; %#ok<AGROW>
    end

    %% Analysis main scanline
    THETA = vector.ori;
    coord_cross  = sortrows(XYi, 1);   % <-- CHANGED
    spacing_app  = sqrt(diff(coord_cross(:,1)).^2+diff(coord_cross(:,2)).^2);
    spacing_real = spacing_app .* abs(sin(pi/2 - mean(THETA) - best_scanline.theta_scanline));
    frequency    = 1/mean(spacing_real);
    fprintf('Spacing frequency for MAIN SCANLINE: %f\n', frequency);
    
    for line = 1:scanline_info.shift_nb
        scanline.iD{2*line+1} = line;
        scanline.dX{2*line+1} = -1*line*deltaX;
        scanline.dY{2*line+1} = line*deltaY;
        scanline.iD{2*line}   = -1*line;
        scanline.dX{2*line}   = line*deltaX;
        scanline.dY{2*line}   = -1*line*deltaY;

        P(2*line)   = plot(Xsl{1}-line*deltaX,Ysl{1}+line*deltaY,'--','LineWidth',0.3); %#ok<AGROW>
        P(2*line+1) = plot(Xsl{1}+line*deltaX,Ysl{1}-line*deltaY,'--','LineWidth',0.3); %#ok<AGROW>
        
        XYi_up   = [];
        XYi_down = [];
        
        for i=1:length(nodes.iD)
            [xi,yi] = polyxpoly(nodes.x{i}, nodes.y{i}, Xsl{1}-line*deltaX,(Ysl{1}+line*deltaY));
            XYi_up = [XYi_up; xi yi]; %#ok<AGROW>
            
            [xi,yi] = polyxpoly(nodes.x{i}, nodes.y{i}, Xsl{1}+line*deltaX,(Ysl{1}-line*deltaY));
            XYi_down = [XYi_down; xi yi]; %#ok<AGROW>
        end
        
        %% Spacing analysis (ONLY intersections)
        coord_cross_up   = sortrows(XYi_up, 1);     % <-- CHANGED
        coord_cross_down = sortrows(XYi_down, 1);   % <-- CHANGED
        
        spacing_app_up    = sqrt(diff(coord_cross_up(:,1)).^2+diff(coord_cross_up(:,2)).^2);
        spacing_app_down  = sqrt(diff(coord_cross_down(:,1)).^2+diff(coord_cross_down(:,2)).^2);
        spacing_real_up   = spacing_app_up .* abs(sin(pi/2 - mean(THETA) - best_scanline.theta_scanline));
        spacing_real_down = spacing_app_down .* abs(sin(pi/2 - mean(THETA) - best_scanline.theta_scanline));
        
        frequency_up   = 1/mean(spacing_real_up);
        frequency_down = 1/mean(spacing_real_down);
        
        fprintf('Linear fracture frequency (up %d): %f\n', line, frequency_up);
        fprintf('Linear fracture frequency (down %d): %f\n', line, frequency_down);
        
        max_line = max([size(spacing_real,1), length(spacing_real_up), length(spacing_real_down)]);
        
        spacing_app_up    = [spacing_app_up; nan(max_line-length(spacing_app_up),1)]; %#ok<AGROW>
        spacing_real_up   = [spacing_real_up; nan(max_line-length(spacing_real_up),1)]; %#ok<AGROW>
        spacing_app_down  = [spacing_app_down; nan(max_line-length(spacing_app_down),1)]; %#ok<AGROW>
        spacing_real_down = [spacing_real_down; nan(max_line-length(spacing_real_down),1)]; %#ok<AGROW>
        
        spacing_app  = [spacing_app; nan(max_line-size(spacing_app,1), size(spacing_app,2))]; %#ok<AGROW>
        spacing_real = [spacing_real; nan(max_line-size(spacing_real,1), size(spacing_real,2))]; %#ok<AGROW>
        
        spacing_app  = [spacing_app spacing_app_up spacing_app_down]; %#ok<AGROW>
        spacing_real = [spacing_real spacing_real_up spacing_real_down]; %#ok<AGROW>
    end
    
   plot(Xb{1}, Yb{1}, 'w-.', 'LineWidth', 0.0001);
   %plot(Xb{1}, Yb{1}, 'g-.', 'LineWidth', 1, 'Visible', 'off');
plot_nodes(nodes);
axis equal;
%axis tight;

% Export the figure as a JPEG with 900 DPI
print('my_figure','-djpeg','-r900');
    
      %% EXPORT real spacing to CSV  <<< ONLY ADDITION
    writematrix(spacing_real, 'spacing_real_linear_scanline.csv');
end
