function [idXY_matrice, idX1X2Y1Y2_matrice, centers_matrice, rectInfo] = create_synthetic_2(wantedJoints)

    % wantedJoints = nb_joints - orientation - std_orientation - traceLength - spacing
    % spacing is currently ignored

    nbJointSet = size(wantedJoints, 1);
    idX1X2Y1Y2_matrice = [];
    centers_matrice = [];

    for set = 1:nbJointSet

        %-- Joint information
        jointInfo   = wantedJoints(set,:);
        nbJoints    = jointInfo(1);
        orientation = jointInfo(2);
        ori_std     = jointInfo(3);
        traceLength = jointInfo(4)/2; 
        spacing     = jointInfo(5); %#ok<NASGU>

        %-- Domain size in meters
        Lx = 200;
        Ly = 200;

        %-- Create random trace centers
        aleatoire = rand(nbJoints,4);
        aleatoire(:,1) = Lx * aleatoire(:,1);
        aleatoire(:,2) = Ly * aleatoire(:,2);

        centerX = aleatoire(:,1);
        centerY = aleatoire(:,2);

        centers_matrice = [centers_matrice; [centerX, centerY]];

        %-- Length following negative exponential law
        aleatoire(:,3) = -traceLength * log(1 - aleatoire(:,3));

        %-- Orientation
        orientation_Vector = random('norm', orientation, ori_std, nbJoints, 1);

        orientation_Vector(orientation_Vector < 0) = ...
            orientation_Vector(orientation_Vector < 0) + 180;

        orientation_Vector(orientation_Vector > 180) = ...
            orientation_Vector(orientation_Vector > 180) - 180;

        orientation_Vector(orientation_Vector <= 90) = ...
            90 - orientation_Vector(orientation_Vector <= 90);

        orientation_Vector(orientation_Vector > 90) = ...
            270 - orientation_Vector(orientation_Vector > 90);

        aleatoire(:,4) = orientation_Vector;

        %-- Endpoints
        dx = aleatoire(:,3) .* cosd(aleatoire(:,4));
        dy = aleatoire(:,3) .* sind(aleatoire(:,4));

        X1 = centerX - dx;
        X2 = centerX + dx;
        Y1 = centerY - dy;
        Y2 = centerY + dy;

        X = [X1, X2];
        Y = [Y1, Y2];

        idX1X2Y1Y2_matrice = [idX1X2Y1Y2_matrice; [X, Y]];
    end

    %-- Add IDs
    id = (1:size(idX1X2Y1Y2_matrice, 1))';
    idX1X2Y1Y2_matrice = [id, idX1X2Y1Y2_matrice];

    %-- Add IDs to centers
    centers_matrice = [id, centers_matrice];

    %-- Convert endpoint format
    idXY_matrice = idx1x2y1y2_to_idxy(idX1X2Y1Y2_matrice);

    % ---------------------------------------------------------
    % Trace lengths and total trace length
    % ---------------------------------------------------------

    trace_lengths = sqrt( ...
        (idX1X2Y1Y2_matrice(:,3) - idX1X2Y1Y2_matrice(:,2)).^2 + ...
        (idX1X2Y1Y2_matrice(:,5) - idX1X2Y1Y2_matrice(:,4)).^2 );

    total_trace_length_m = sum(trace_lengths);

    % ---------------------------------------------------------
    % Bounding rectangle based on maximal generated trace extent
    % ---------------------------------------------------------

    allX = [idX1X2Y1Y2_matrice(:,2); idX1X2Y1Y2_matrice(:,3)];
    allY = [idX1X2Y1Y2_matrice(:,4); idX1X2Y1Y2_matrice(:,5)];

    xmin = min(allX);
    xmax = max(allX);
    ymin = min(allY);
    ymax = max(allY);

    width  = xmax - xmin;
    height = ymax - ymin;
    area_m2 = width * height;

    rectInfo.xmin = xmin;
    rectInfo.xmax = xmax;
    rectInfo.ymin = ymin;
    rectInfo.ymax = ymax;
    rectInfo.width = width;
    rectInfo.height = height;
    rectInfo.area_m2 = area_m2;
    rectInfo.trace_lengths = trace_lengths;
    rectInfo.total_trace_length_m = total_trace_length_m;

    fprintf('Bounding rectangle area = %.4f m^2\n', area_m2);
    fprintf('Width = %.4f m, Height = %.4f m\n', width, height);
    fprintf('Total trace length = %.4f m\n', total_trace_length_m);

    % ---------------------------------------------------------
    % Plot traces, bounding rectangle, and highlighted centers
    % ---------------------------------------------------------

    figure;
    hold on;
    axis equal;
    box on;
    grid on;

    % Plot traces
    for i = 1:size(idX1X2Y1Y2_matrice, 1)
        plot([idX1X2Y1Y2_matrice(i,2), idX1X2Y1Y2_matrice(i,3)], ...
             [idX1X2Y1Y2_matrice(i,4), idX1X2Y1Y2_matrice(i,5)], ...
             'k-', 'LineWidth', 1);
    end

    % Plot trace centers
    plot(centers_matrice(:,2), centers_matrice(:,3), ...
         'ro', 'MarkerFaceColor', 'r', 'MarkerSize', 8);

    % Plot bounding rectangle
    rectangle('Position', [xmin, ymin, width, height], ...
              'EdgeColor', 'b', ...
              'LineWidth', 2, ...
              'LineStyle', '--');

    xlabel('X [m]');
    ylabel('Y [m]');

    title(sprintf('Synthetic traces; area = %.2f m^2; total length = %.2f m', ...
          area_m2, total_trace_length_m));

    legend({'Synthetic traces', 'Trace centers', 'Bounding rectangle'}, ...
           'Location', 'best');

    hold off;

end