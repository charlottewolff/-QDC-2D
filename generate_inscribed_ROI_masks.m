%% ========================================================================
%  STANDALONE SCRIPT - generate ROI masks from a discontinuity trace map
%  ------------------------------------------------------------------------
%  Reads a trace map (comma-separated: ID, X, Y; multiple rows per trace)
%  and writes ROI polygons as Di-2A mask files (tab-separated: ID, X, Y;
%  closed polygon; ID = 1) that import as a normal mask (mask.bool = 2).
%
%  Produces six mask files used for further abundance analysis:
%    MASK_trace_outline.txt   - trace-map outline itself (concave, see 'shrink')
%    MASK_rect_around.txt     - bounding rectangle AROUND the traces
%    MASK_inscribed_rect.txt  - max-area rectangle (any rotation) INSIDE outline
%    MASK_inscribed_convex.txt- convex polygon INSIDE outline 
%    MASK_inscribed_circle.txt- largest circle INSIDE outline 
%    MASK_inscribed_square.txt- largest square (any rotation) INSIDE outline
%
%  HOW TO USE: edit the paths in the SETTINGS block, then press Run.
%  Tested logic, but inspect the QC figure before using the masks.
%% ========================================================================

clear; clc; close all;

%% ----------------------- USER INPUT DATA --------------------------
traceFile = 'D:\OneDrive - RGNf\_POSLIJEDIPLOMSKI\___DOKTORSKA_DISERTACIJA\DFN_analysis\03_P21\JS-0_traces.txt';   % <-- full path to your trace .txt
outDir    = 'D:\OneDrive - RGNf\_POSLIJEDIPLOMSKI\___DOKTORSKA_DISERTACIJA\DFN_analysis\03_P21\JS-0_automatic_ROI';              % <-- folder where masks are saved

shrink    = 0.5;    % outline tightness: 0 = convex hull, 1 = tight concave outline
nAngles   = 180;    % rotation steps over 0-90 deg for the inscribed rectangle
nGrid     = 600;    % rasterisation resolution (higher = more accurate, slower)
decimals  = 6;      % decimals written to the mask files
doPlot    = true;   % draw QC figure (always check it)
%% ------------------------------------------------------------------------

if ~exist(outDir,'dir'), mkdir(outDir); end

%% 1. Read trace map ------------------------------------------------------
if exist(traceFile,'file') ~= 2
    error('Trace file not found:\n  %s\nCheck the path / filename.', traceFile);
end
try
    M = readmatrix(traceFile,'Delimiter',',');
catch
    fid = fopen(traceFile,'r');
    C = textscan(fid,'%f%f%f','Delimiter',',','CollectOutput',true);
    fclose(fid);
    M = C{1};
end
M = M(all(~isnan(M(:,1:3)),2),:);
if isempty(M) || size(M,2) < 3
    error('Could not parse three numeric columns (ID,X,Y) from the file.');
end
ids = M(:,1);  X = M(:,2);  Y = M(:,3);
uid = unique(ids,'stable');
fprintf('Read %d vertices in %d traces.\n', size(M,1), numel(uid));

%% 2. Trace-map outline ("connect the outer points") ---------------------
k = boundary(X, Y, shrink);
outX = X(k);  outY = Y(k);
outline = polyshape(outX, outY, 'Simplify', true);

%% 3. Rectangle AROUND the traces (axis-aligned bounding box) -------------
bx = [min(X) max(X) max(X) min(X)]';
by = [min(Y) min(Y) max(Y) max(Y)]';

%% 4. Maximal inscribed rectangle (any rotation) -------------------------
bestArea = 0; rectX = []; rectY = []; rectAngDeg = 0;
for kk = 0:nAngles-1
    th = (pi/2) * kk / nAngles;
    R  = [cos(th) -sin(th); sin(th) cos(th)];
    P  = [outX outY] * R;
    rxp = P(:,1); ryp = P(:,2);
    gx = linspace(min(rxp),max(rxp),nGrid);
    gy = linspace(min(ryp),max(ryp),nGrid);
    [GX,GY] = meshgrid(gx,gy);
    inMask = inpolygon(GX,GY,rxp,ryp);
    % largest all-true axis-aligned rectangle in inMask (histogram method)
    [m,n] = size(inMask); heights = zeros(1,n);
    aBest = 0; rr1=0; rr2=0; cc1=0; cc2=0;
    for i = 1:m
        heights = (heights + 1) .* inMask(i,:);
        hh = [heights 0]; st = zeros(1,n+1); sp = 0; jj = 1;
        while jj <= numel(hh)
            if sp==0 || hh(jj) >= hh(st(sp))
                sp=sp+1; st(sp)=jj; jj=jj+1;
            else
                tp=st(sp); sp=sp-1;
                if sp==0, width=jj-1; leftIdx=1; else, width=jj-st(sp)-1; leftIdx=st(sp)+1; end
                a = hh(tp)*width;
                if a > aBest, aBest=a; rr2=i; rr1=i-hh(tp)+1; cc1=leftIdx; cc2=jj-1; end
            end
        end
    end
    if aBest==0, continue; end
    w = gx(cc2)-gx(cc1); h = gy(rr2)-gy(rr1); ar = w*h;
    if ar > bestArea
        corners = [gx(cc1) gy(rr1); gx(cc2) gy(rr1); gx(cc2) gy(rr2); gx(cc1) gy(rr2)];
        cornersO = corners * R.';
        rectX = cornersO(:,1); rectY = cornersO(:,2);
        bestArea = ar; rectAngDeg = th*180/pi;
    end
end

%% 5. Inscribed convex polygon (grow from inside seed) ------------------
%  Start from the inscribed rectangle (guaranteed inside the outline) and
%  greedily add outline vertices, keeping each only while the convex hull
%  stays fully inside the outline. Yields a large convex polygon strictly
%  inside the concave outline (approximate maximum-area).
seedXY = [rectX(:) rectY(:)];
if isempty(seedXY)
    cxy = mean([outX outY],1);
    seedXY = [outX(1) outY(1); outX(round(end/3)) outY(round(end/3)); cxy];
end
% shrink the seed toward its centroid until it is strictly inside the outline
cen = mean(seedXY,1); f = 1.0;
while ~hullInsideOutline(cen + (seedXY-cen)*f, outX, outY) && f > 0.5
    f = f*0.98;
end
seedXY = cen + (seedXY-cen)*f;
cur = seedXY;
cand = [outX(:) outY(:)];
used = false(size(cand,1),1);
improving = true;
while improving
    improving = false;
    bestA = polyarea(cur(:,1),cur(:,2));
    bestP = []; bestIdx = 0;
    for ci = 1:size(cand,1)
        if used(ci), continue; end
        trial = [cur; cand(ci,:)];
        kk = convhull(trial(:,1), trial(:,2));
        hp = trial(kk(1:end-1),:);                 % hull vertices (open)
        if hullInsideOutline(hp, outX, outY)
            a = polyarea(hp(:,1), hp(:,2));
            if a > bestA + 1e-12
                bestA = a; bestP = hp; bestIdx = ci;
            end
        end
    end
    if ~isempty(bestP)
        cur = bestP; used(bestIdx) = true; improving = true;
    end
end
cvxX = cur(:,1); cvxY = cur(:,2);

%% 5b. Largest inscribed circle (pole of inaccessibility) ----------------
%  Centre = interior point farthest from the outline; radius = that distance.
%  Written as a finely sampled polygon so it imports like any other mask.
ngC = max(nGrid, 300);
gxc = linspace(min(outX), max(outX), ngC);
gyc = linspace(min(outY), max(outY), ngC);
[GXc, GYc] = meshgrid(gxc, gyc);
insC = inpolygon(GXc, GYc, outX, outY);
DD = distToOutline(GXc(:), GYc(:), outX, outY);
DD = reshape(DD, size(GXc));
DD(~insC) = -Inf;
[circR, idxC] = max(DD(:));
circCx = GXc(idxC); circCy = GYc(idxC);
nCircPts = 200;
aC = linspace(0, 2*pi, nCircPts+1).'; aC(end) = [];
circX = circCx + circR*cos(aC);
circY = circCy + circR*sin(aC);

%% 5c. Largest inscribed square (any rotation) ---------------------------
bestSq = 0; sqX = []; sqY = []; sqAngDeg = 0;
for kk = 0:nAngles-1
    th = (pi/2) * kk / nAngles;
    R  = [cos(th) -sin(th); sin(th) cos(th)];
    P  = [outX outY] * R;
    rxp = P(:,1); ryp = P(:,2);
    % EQUAL cell spacing in x and y, so a square in grid cells is a square in
    % real coordinates (otherwise the "square" is a rectangle and undersized).
    hcell = max(max(rxp)-min(rxp), max(ryp)-min(ryp)) / (nGrid-1);
    gx = min(rxp):hcell:max(rxp)+hcell;
    gy = min(ryp):hcell:max(ryp)+hcell;
    [GX, GY] = meshgrid(gx, gy);
    inM = inpolygon(GX, GY, rxp, ryp);
    [sz, bi, bj] = largestSquareInBinary(inM);
    if sz < 2, continue; end
    side = (sz-1)*hcell;
    x2 = gx(bj); y2 = gy(bi); x1 = x2 - side; y1 = y2 - side;
    A = side * side;
    if A > bestSq
        corners  = [x1 y1; x2 y1; x2 y2; x1 y2];
        cornersO = corners * R.';
        sqX = cornersO(:,1); sqY = cornersO(:,2);
        bestSq = A; sqAngDeg = th*180/pi;
    end
end

%% 6. Write mask files ----------------------------------------------------
%  The outline is written from the SIMPLIFIED polyshape (same polygon whose
%  area is reported below), so file and printed area always agree.
[olX, olY] = boundary(outline, 1);      % region 1 = outer ring of the outline
olX = olX(1:end-1); olY = olY(1:end-1); % drop repeated closing vertex (writer re-closes)
writeMaskLocal(fullfile(outDir,'MASK_trace_outline.txt'),    olX,   olY,   decimals);
writeMaskLocal(fullfile(outDir,'MASK_rect_around.txt'),      bx,    by,    decimals);
writeMaskLocal(fullfile(outDir,'MASK_inscribed_rect.txt'),   rectX, rectY, decimals);
writeMaskLocal(fullfile(outDir,'MASK_inscribed_convex.txt'), cvxX,  cvxY,  decimals);
writeMaskLocal(fullfile(outDir,'MASK_inscribed_circle.txt'), circX, circY, decimals);
writeMaskLocal(fullfile(outDir,'MASK_inscribed_square.txt'), sqX,   sqY,   decimals);
fprintf('Masks written to %s\n', outDir);
% All areas computed from each shape's OWN polygon (polyshape), so the printed
% value matches the mask that was written and what Di-2A normalises by.
area_outline        = area(polyshape(olX,   olY));
area_rect_around    = area(polyshape(bx,    by));
area_inscribed_rect = area(polyshape(rectX, rectY));
area_convex         = area(polyshape(cvxX,  cvxY));
area_circle         = area(polyshape(circX, circY));   % polygon area of the 200-gon
area_square         = area(polyshape(sqX,   sqY));
fprintf('\n--- ROI areas (m^2) ---\n');
fprintf('  trace-map outline : %.4f  (%d vertices, shrink %.2f)\n', area_outline, numel(olX), shrink);
fprintf('  rectangle-around (max trace extent): %.4f\n', area_rect_around);
fprintf('  inscribed rectangle : %.4f  (rotation %.2f deg)\n', area_inscribed_rect, rectAngDeg);
fprintf('  inscribed convex polygon : %.4f  (%d vertices)\n', area_convex, numel(cvxX));
fprintf('  inscribed circle : %.4f  (radius %.4f)\n', area_circle, circR);
fprintf('  inscribed square : %.4f  (side %.4f, rotation %.2f deg)\n', area_square, sqrt(area_square), sqAngDeg);

%% 7. QC plot -------------------------------------------------------------
if doPlot
    figure('Color','w'); hold on; axis equal;
    hT = gobjects(1);
    for i = 1:numel(uid)
        mm = ids == uid(i);
        hT = plot(X(mm), Y(mm), '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5);
    end
    hO = plot([olX; olX(1)],   [olY; olY(1)],   'k-',  'LineWidth', 1.2);
    hB = plot([bx; bx(1)],     [by; by(1)],     'b--', 'LineWidth', 1.2);
    hR = plot([rectX; rectX(1)],[rectY; rectY(1)], 'r-', 'LineWidth', 1.5);
    hC = plot([cvxX; cvxX(1)], [cvxY; cvxY(1)],  '-', 'Color',[0 0.5 0], 'LineWidth', 1.5);
    hI = plot([circX; circX(1)],[circY; circY(1)], 'm-', 'LineWidth', 1.5);
    hS = plot([sqX; sqX(1)],   [sqY; sqY(1)],    '-', 'Color',[0.9 0.5 0], 'LineWidth', 1.5);
    % explicit handles: one legend entry per shape (not one per trace)
    legend([hT hO hB hR hC hI hS], ...
           {'traces','trace-map outline','rectangle around', ...
            'inscribed rectangle','inscribed convex polygon', ...
            'inscribed circle','inscribed square'}, 'Location','bestoutside');
    title('ROI masks - QC (check before use)'); hold off;
end


%% ----------------------- local helper (containment) --------------------
function tf = hullInsideOutline(P, oX, oY)
% True if convex polygon P lies inside the outline polygon (oX,oY).
% Exact containment test: P is inside iff the area of (P intersect outline)
% equals the area of P. Robust for concave outlines and correctly rejects a
% convex polygon whose edge bridges a concave bay (which an edge-crossing
% test would miss, because the chord only touches the outline at shared
% vertices while passing through outside area).
    if size(P,1) < 3, tf = false; return; end
    ws = warning('off','MATLAB:polyshape:repairedBySimplify');
    PA  = polyshape(P(:,1), P(:,2), 'Simplify', true);
    OA  = polyshape(oX(:),  oY(:),  'Simplify', true);
    int = intersect(PA, OA);
    warning(ws);
    aP = area(PA);
    tf = aP > 0 && abs(area(int) - aP) < 1e-6 * aP;
end

%% ----------------------- local helper (distance) -----------------------
function dmin = distToOutline(px, py, oX, oY)
% Distance from each point (px,py) to the outline polygon boundary (oX,oY).
    oX = oX(:); oY = oY(:);
    if oX(1) ~= oX(end) || oY(1) ~= oY(end)
        oX = [oX; oX(1)]; oY = [oY; oY(1)];
    end
    dmin = inf(size(px));
    for j = 1:numel(oX)-1
        ax = oX(j); ay = oY(j); bx = oX(j+1); by = oY(j+1);
        dx = bx-ax; dy = by-ay; L2 = dx*dx + dy*dy;
        if L2 == 0
            t = zeros(size(px));
        else
            t = ((px-ax)*dx + (py-ay)*dy) / L2;
        end
        t = max(0, min(1, t));
        cx = ax + t*dx; cy = ay + t*dy;
        dmin = min(dmin, hypot(px-cx, py-cy));
    end
end

%% ----------------------- local helper (square) -------------------------
function [best, bi, bj] = largestSquareInBinary(B)
% Largest all-true axis-aligned square in a logical matrix (DP method).
% Returns square size in cells and the bottom-right cell (bi,bj).
    [m, n] = size(B);
    dp = zeros(m, n); best = 0; bi = 1; bj = 1;
    for i = 1:m
        for j = 1:n
            if B(i,j)
                if i == 1 || j == 1
                    dp(i,j) = 1;
                else
                    dp(i,j) = 1 + min([dp(i-1,j), dp(i,j-1), dp(i-1,j-1)]);
                end
                if dp(i,j) > best, best = dp(i,j); bi = i; bj = j; end
            end
        end
    end
end

%% ----------------------- local helper (writer) -------------------------
function writeMaskLocal(fname, X, Y, dec)
    X = X(:); Y = Y(:);
    if X(1) ~= X(end) || Y(1) ~= Y(end)
        X = [X; X(1)]; Y = [Y; Y(1)];
    end
    fid = fopen(fname,'w');
    if fid < 0, error('Cannot open %s for writing.', fname); end
    fmt = sprintf('1\t%%.%df\t%%.%df\r\n', dec, dec);
    for i = 1:numel(X)
        fprintf(fid, fmt, X(i), Y(i));
    end
    fclose(fid);
end
