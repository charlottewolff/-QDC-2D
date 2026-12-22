function result = circleAnalysis(x1, x2, y1, y2, R, poly_id, endpoint_real)

    n = numel(x1);
    intersections = [];
    inside_points = [];
    lengths_inside = zeros(n,1);

    maxID = max(poly_id);
    poly_hits = false(maxID,1);

    for i = 1:n

        xA = x1(i);  yA = y1(i);
        xB = x2(i);  yB = y2(i);

        dx = xB - xA;
        dy = yB - yA;

        a = dx^2 + dy^2;
        b = 2*(xA*dx + yA*dy);
        c = xA^2 + yA^2 - R^2;

        delta = b^2 - 4*a*c;
        t_values = [];

        if delta >= 0
            t1 = (-b - sqrt(delta)) / (2*a);
            t2 = (-b + sqrt(delta)) / (2*a);
            t_values = [t1, t2];
        end

        t_valid = t_values(t_values >= 0 & t_values <= 1);

        for t = t_valid
            xi = xA + t*dx;
            yi = yA + t*dy;
            intersections = [intersections; xi, yi];
        end

        distA = hypot(xA, yA);
        distB = hypot(xB, yB);

        %% Count only real endpoints for Mauldon P20
        inside = [];

        if distA <= R && endpoint_real(i,1)
            inside = [inside; xA, yA];
        end

        if distB <= R && endpoint_real(i,2)
            inside = [inside; xB, yB];
        end

        inside_points = [inside_points; inside];

        %% Length inside circle remains unchanged
        pts = [];

        if distA <= R
            pts = [pts; xA, yA];
        end

        if distB <= R
            pts = [pts; xB, yB];
        end

        for t = t_valid
            pts = [pts; xA + t*dx, yA + t*dy];
        end

        in_mask = vecnorm(pts, 2, 2) <= R + 1e-10;
        pts_in = pts(in_mask, :);

        if size(pts_in,1) >= 2
            D = pdist(pts_in);
            lengths_inside(i) = max(D);
        else
            lengths_inside(i) = 0;
        end

        %% Polyline is counted if it interacts with the circle
        if (~isempty(t_valid)) || distA <= R || distB <= R
            poly_hits(poly_id(i)) = true;
        end

    end

    result.intersections         = intersections;
    result.inside_points         = inside_points;
    result.lengths_inside        = lengths_inside;
    result.n_intersections       = size(intersections,1);
    result.n_inside_points       = size(inside_points,1);
    result.total_length          = sum(lengths_inside);
    result.n_polylines_inside    = sum(poly_hits);

end