function [intensity_estimator, density_estimator, traceLength_estimator, ...
            directP21, directP20app, globalP21, globalP20, nFullCircles] = circularScanline(nodes, nbCircles, mask)

    [~, id_x1x2y1y2_matrice] = polylines_to_lines(nodes);
    
    %% Trace length
    poly_id = id_x1x2y1y2_matrice(:,1);
    id_x1x2y1y2_matrice(:,1) = [];

    x  = [id_x1x2y1y2_matrice(:,1) id_x1x2y1y2_matrice(:,2)];
    dx = x(:,1)-x(:,2);
    y  = [id_x1x2y1y2_matrice(:,3) id_x1x2y1y2_matrice(:,4)];
    dy = y(:,1)-y(:,2);
    lT = sqrt(dx.^2+dy.^2);

    x1 = x(:,1); x2 = x(:,2);
    y1 = y(:,1); y2 = y(:,2);
    
    %% Drawing window
    xmin_tr = min(cellfun(@(v) min(v(:)), nodes.x));
    xmax_tr = max(cellfun(@(v) max(v(:)), nodes.x));
    ymin_tr = min(cellfun(@(v) min(v(:)), nodes.y));
    ymax_tr = max(cellfun(@(v) max(v(:)), nodes.y));

    xmin = xmin_tr; xmax = xmax_tr;
    ymin = ymin_tr; ymax = ymax_tr;

    if mask.bool > 0 && isfield(mask,'X_mask') && isfield(mask,'Y_mask')
        xmin = min(xmin_tr, min(mask.X_mask));
        xmax = max(xmax_tr, max(mask.X_mask));
        ymin = min(ymin_tr, min(mask.Y_mask));
        ymax = max(ymax_tr, max(mask.Y_mask));
    end
           
    %% Create circles
    circleSpacingFactor = 0.5;   % 0.5 = current overlap, 1.0 = touching circles

    dx = max((xmax-xmin),(ymax-ymin))/(nbCircles-1);
    R  = dx/2;

    circleSpacing = circleSpacingFactor * 2 * R;

    [xw,yw] = meshgrid((xmin+R):circleSpacing:(xmax), ...
                       (ymin+R):circleSpacing:(ymax));

    xw = xw(:);
    yw = yw(:);

    fprintf('Circle spacing factor = %f\n', circleSpacingFactor);
    fprintf('Circle centre spacing = %f\n', circleSpacing);
    
    %% Mask selection and filtering
    switch mask.bool
        case 0
            isInside = true(1,length(xw));

        case 1
            disp('Create the mask where to apply circular scanline (double click to stop).')
            h = drawpolygon();
            mask.X_mask  = h.Position(:,1);
            mask.Y_mask  = h.Position(:,2);
            disp('Mask created.')
            isInside = inpolygon(xw, yw, mask.X_mask, mask.Y_mask);

        case 2
            h = drawpolygon('Position',[mask.X_mask(:), mask.Y_mask(:)]);
            isInside = inpolygon(xw, yw, mask.X_mask, mask.Y_mask);
    end

    %% ROI polygon
    if mask.bool == 0
        roiPoly = polyshape([xmin xmax xmax xmin], [ymin ymin ymax ymax]);
    else
        roiPoly = polyshape(mask.X_mask(:), mask.Y_mask(:));
    end

    %% Clip traces to the mask (only when a mask is applied)
    %  Circle placement (centres, R, spacing) is defined above and is NOT
    %  affected by this step. We only restrict the trace network to the mask
    %  so that every downstream length/count refers to (trace n mask). The
    %  effective (mask-clipped) circle area computed later is left unchanged.
    if mask.bool > 0 && isfield(mask,'X_mask') && isfield(mask,'Y_mask')
        [x1, x2, y1, y2, poly_id] = clipSegmentsToPolygon( ...
            x1, x2, y1, y2, poly_id, mask.X_mask(:), mask.Y_mask(:));

        if isempty(x1)
            warning('No trace segments fall inside the mask; results will be empty.');
        end

        % Recompute segment lengths for the clipped network
        lT = hypot(x2 - x1, y2 - y1);
    end

    %% Global ROI abundance estimators
    A_global = area(roiPoly);

    L_global = sum(lT);
    N_global = length(unique(poly_id));

    P21_global = L_global / A_global;
    P20_global = N_global / A_global;

    fprintf('\n--- GLOBAL ROI ESTIMATORS ---\n');
    fprintf('ROI area A = %f\n', A_global);
    fprintf('Cumulative trace length = %f\n', L_global);
    fprintf('Trace count = %d\n', N_global);
    fprintf('Global P21 = %f\n', P21_global);
    fprintf('Global P20 = %f\n', P20_global);
    fprintf('-----------------------------\n\n');

    %% Endpoint real/fake detection
    tol = 1e-6 * max(xmax-xmin, ymax-ymin);
    endpoint_real = true(length(x1),2);

    if mask.bool == 0
        onRect1 = abs(x1-xmin)<tol | abs(x1-xmax)<tol | ...
                  abs(y1-ymin)<tol | abs(y1-ymax)<tol;

        onRect2 = abs(x2-xmin)<tol | abs(x2-xmax)<tol | ...
                  abs(y2-ymin)<tol | abs(y2-ymax)<tol;

        endpoint_real(:,1) = ~onRect1;
        endpoint_real(:,2) = ~onRect2;
    else
        endpoint_real(:,1) = ~isPointOnPolygonBoundary(x1,y1,mask.X_mask(:),mask.Y_mask(:),tol);
        endpoint_real(:,2) = ~isPointOnPolygonBoundary(x2,y2,mask.X_mask(:),mask.Y_mask(:),tol);
    end

    %% Circle area setup
    theta_area = linspace(0, 2*pi, 200);
    circle_area_vect = NaN(1,length(xw));
    circle_full_vect = false(1,length(xw));

    full_circle_area = pi*R^2;
    area_tol = 1e-4 * full_circle_area;

    %% Store mask outline
    if mask.bool == 0
        maskOutlineX = [xmin xmax xmax xmin xmin];
        maskOutlineY = [ymin ymin ymax ymax ymin];
    elseif isfield(mask,'X_mask') && isfield(mask,'Y_mask')
        maskOutlineX = mask.X_mask(:);
        maskOutlineY = mask.Y_mask(:);
    else
        maskOutlineX = [];
        maskOutlineY = [];
    end
    
    %% Preallocate raw result vectors
    intensity_vect      = NaN(1,length(xw));
    density_vect        = NaN(1,length(xw));
    total_length_vect   = NaN(1,length(xw));
    polyline_count_vect = NaN(1,length(xw));

    s = struct();

    %% Analysis
    for nc = 1:length(xw)

        if isInside(nc)

            xc = xw(nc);
            yc = yw(nc);

            circleX = xc + R*cos(theta_area);
            circleY = yc + R*sin(theta_area);

            circlePoly  = polyshape(circleX, circleY);
            overlapPoly = intersect(circlePoly, roiPoly);

            circle_poly_area = area(circlePoly);
            area_eff = area(overlapPoly);

            circle_area_vect(nc) = area_eff;
            circle_full_vect(nc) = abs(area_eff - circle_poly_area) < area_tol;

            x_1 = x1-xc;
            x_2 = x2-xc;
            y_1 = y1-yc;
            y_2 = y2-yc;
            
            result = circleAnalysis(x_1, x_2, y_1, y_2, R, poly_id, endpoint_real);

            intensity_vect(nc)      = result.n_intersections;
            density_vect(nc)        = result.n_inside_points;
            total_length_vect(nc)   = result.total_length;
            polyline_count_vect(nc) = result.n_polylines_inside;

            s.xC{nc} = xc+R*cos(0:2*pi/100:2*pi); 
            s.yC{nc} = yc+R*sin(0:2*pi/100:2*pi);
            s.xT{nc} = [x_1 x_2]+xc;
            s.yT{nc} = [y_1 y_2]+yc;
        end
    end

    %% Calculate estimators
    M = calculateMauldonEstimators(intensity_vect,density_vect,R,circle_full_vect);
    D = calculateDirectEstimators(total_length_vect,polyline_count_vect,circle_area_vect);

    fprintf('R = %f\n',R)

    intensity_estimator   = M.P21_mean;
    density_estimator     = M.P20_mean;
    traceLength_estimator = M.traceLength_mean;

    %% Plot all analysed circles
    intersectedCount    = 0;
    nonIntersectedCount = 0;

    figure(1),clf
    hold on
    axis equal
    title('All analysed circles')

    for c = 1:length(xw)
        if isInside(c)
            xlim([xmin-0.1, xmax+0.1]);
            ylim([ymin-0.1, ymax+0.1]);

            if intensity_vect(c)+density_vect(c) > 0
                plot(s.xC{c},s.yC{c},'g-');
                plot(s.xT{c}',s.yT{c}','b-','LineWidth',0.2);
                intersectedCount = intersectedCount + 1;
            else
                plot(s.xC{c},s.yC{c},'r-','LineWidth',0.2);
                nonIntersectedCount = nonIntersectedCount + 1;
            end
        end
    end

    fprintf('Number of traces = %d\n', length(x1));
    fprintf('Number of green endpoints = %d\n', ...
        sum(endpoint_real(:,1)) + sum(endpoint_real(:,2)));

   plot(x1(endpoint_real(:,1)), y1(endpoint_real(:,1)), ...
       'go','MarkerFaceColor','g','MarkerSize',4)

    plot(x2(endpoint_real(:,2)), y2(endpoint_real(:,2)), ...
        'go','MarkerFaceColor','g','MarkerSize',4)

    plot(x1(~endpoint_real(:,1)), y1(~endpoint_real(:,1)), ...
        'ro','MarkerFaceColor','r','MarkerSize',6)

    plot(x2(~endpoint_real(:,2)), y2(~endpoint_real(:,2)), ...
       'ro','MarkerFaceColor','r','MarkerSize',6)

    if ~isempty(maskOutlineX)
        plot(maskOutlineX,maskOutlineY,'k-','LineWidth',2)
    end

    hold off


%% QC Figure 1: circles used for Mauldon estimators
    figure()
    hold on
    axis equal
    title('Circles used for Mauldon estimators')

    % traces (plotted first so the green circles sit on top)
    for tr = 1:length(x1)
        plot([x1(tr) x2(tr)], [y1(tr) y2(tr)], 'k-', 'LineWidth', 0.8);
    end

    for c = 1:length(xw)
        if isInside(c) && circle_full_vect(c)
            plot(s.xC{c},s.yC{c},'g-','LineWidth',0.1);
        end
    end

    if ~isempty(maskOutlineX)
        plot(maskOutlineX,maskOutlineY,'k-','LineWidth',2)
    end

    xlim([xmin-0.1, xmax+0.1]);
    ylim([ymin-0.1, ymax+0.1]);
    hold off

  %% QC Figure 2: circles used for direct estimators
    figure()
    hold on
    axis equal
    title('Circles used for direct estimators')

    % traces (plotted first so the blue circles sit on top)
    for tr = 1:length(x1)
        plot([x1(tr) x2(tr)], [y1(tr) y2(tr)], 'k-', 'LineWidth', 0.8);
    end

    for c = 1:length(xw)
        if isInside(c)
            plot(s.xC{c},s.yC{c},'b-','LineWidth',0.1);
        end
    end

    if ~isempty(maskOutlineX)
        plot(maskOutlineX,maskOutlineY,'k-','LineWidth',2)
    end

    xlim([xmin-0.1, xmax+0.1]);
    ylim([ymin-0.1, ymax+0.1]);
    hold off

    %% Print results
    disp('-----------------------')
    fprintf('Number of intersected circles: %d\n', intersectedCount);
    fprintf('Number of non-intersected circles: %d\n', nonIntersectedCount);
    fprintf('Total circles analyzed: %d\n', intersectedCount + nonIntersectedCount);
    fprintf('Number of full circles used for Mauldon estimators: %d\n', M.n_full_circles);
    disp('-----------------------')

    fprintf('Mean intensity estimator : %f\n', M.P21_mean);
    fprintf('Mean density estimator : %f\n', M.P20_mean);
    fprintf('Mean trace length estimator : %f\n', M.traceLength_mean);

    fprintf('Mean intensity - method 2 : %f\n', D.P21_direct_mean);
    fprintf('Mean apparent density : %f\n', D.P20_apparent_mean);

    disp('-----------------------')

    if M.n_full_circles > 0
        fprintf('Mean/std intensity : %f / %f\n', M.P21_mean, M.P21_std)
        fprintf('Mean/std density  : %f / %f\n', M.P20_mean, M.P20_std)
    else
        fprintf('Mean/std intensity : NaN / NaN (no full circles)\n')
        fprintf('Mean/std density  : NaN / NaN (no full circles)\n')
    end

    M.intensity_raw_vect = intensity_vect;
    M.density_raw_vect   = density_vect;
    M.circle_full_vect   = circle_full_vect;

    D.total_length_vect        = total_length_vect;
    D.polyline_count_raw_vect  = polyline_count_vect;
    D.circle_area_vect         = circle_area_vect;

    plot_Map_densityIntensity(xw,yw,M,D)

end


function onBoundary = isPointOnPolygonBoundary(px,py,xb,yb,tol)

    if xb(1) ~= xb(end) || yb(1) ~= yb(end)
        xb = [xb; xb(1)];
        yb = [yb; yb(1)];
    end

    onBoundary = false(size(px));

    for k = 1:length(xb)-1
        xA = xb(k);   yA = yb(k);
        xB = xb(k+1); yB = yb(k+1);

        dx = xB - xA;
        dy = yB - yA;

        segLen2 = dx^2 + dy^2;

        if segLen2 == 0
            continue
        end

        t = ((px-xA)*dx + (py-yA)*dy) ./ segLen2;
        t = max(0,min(1,t));

        projX = xA + t*dx;
        projY = yA + t*dy;

        distToSegment = hypot(px-projX, py-projY);

        onBoundary = onBoundary | distToSegment < tol;
    end

end

function [cx1, cx2, cy1, cy2, cpoly_id] = clipSegmentsToPolygon(x1, x2, y1, y2, poly_id, xb, yb)
% Clip line segments to the interior of the polygon (xb, yb).
% Each input segment (x1(i),y1(i))->(x2(i),y2(i)) is intersected with the
% polygon; the portions lying inside are returned as sub-segments, with the
% original poly_id preserved. Handles non-convex masks (a single segment may
% enter/exit the polygon several times). New endpoints created on the mask
% boundary are detected as fake later by isPointOnPolygonBoundary, so they do
% not count as real trace terminations in the Mauldon P20 estimator.

    % Ensure the polygon is closed
    if xb(1) ~= xb(end) || yb(1) ~= yb(end)
        xb = [xb(:); xb(1)];
        yb = [yb(:); yb(1)];
    else
        xb = xb(:); yb = yb(:);
    end

    cx1 = []; cx2 = []; cy1 = []; cy2 = []; cpoly_id = [];

    n = numel(x1);
    for i = 1:n
        xA = x1(i); yA = y1(i);
        xB = x2(i); yB = y2(i);

        dx = xB - xA;
        dy = yB - yA;

        % Parameters t in [0,1] where the segment crosses a polygon edge
        tcross = [];
        for k = 1:numel(xb)-1
            xC = xb(k);   yC = yb(k);
            ex = xb(k+1) - xC;
            ey = yb(k+1) - yC;

            denom = dx*ey - dy*ex;
            if abs(denom) < 1e-14
                continue    % parallel / degenerate edge, skip
            end

            t = ((xC - xA)*ey - (yC - yA)*ex) / denom;   % along the segment
            u = ((xC - xA)*dy - (yC - yA)*dx) / denom;   % along the edge

            if t >= -1e-12 && t <= 1+1e-12 && u >= -1e-12 && u <= 1+1e-12
                tcross(end+1) = min(max(t,0),1);   %#ok<AGROW>
            end
        end

        % Break the segment at 0, 1, and every crossing; keep inside pieces
        tlist = unique([0; tcross(:); 1]);

        for j = 1:numel(tlist)-1
            ta = tlist(j);
            tb = tlist(j+1);
            if tb - ta < 1e-12
                continue
            end

            tm = 0.5*(ta + tb);
            xm = xA + tm*dx;
            ym = yA + tm*dy;

            if inpolygon(xm, ym, xb, yb)
                cx1(end+1,1)     = xA + ta*dx;   %#ok<AGROW>
                cy1(end+1,1)     = yA + ta*dy;   %#ok<AGROW>
                cx2(end+1,1)     = xA + tb*dx;   %#ok<AGROW>
                cy2(end+1,1)     = yA + tb*dy;   %#ok<AGROW>
                cpoly_id(end+1,1) = poly_id(i);  %#ok<AGROW>
            end
        end
    end
end
