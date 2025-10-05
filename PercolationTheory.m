%==========================================================================
% PARAMETERS AND STATE DEFINITIONS
%==========================================================================

% --- Simulation Parameters ---
N = 200;                 % Size of the lattice (N x N)
max_steps = 150;
delay = 0.01;

% --- Core Fire States (6 States for Visualization and Logic) ---
STATE_ASH = 1;           % Black (Burnt out / Cleared Land)
STATE_TREE_HARDWOOD = 2; % Green (Lower Fuel)
STATE_TREE_PINE = 3;     % Dark Green (Higher Fuel)
STATE_BURNING_1 = 4;     % Red (Newly Burning - Spreads fire)
STATE_BURNING_2 = 5;     % Dark Red (Old Burning - Turns to ash next step)
STATE_SEA = 6;           % Bright Blue (Constant Firebreak)

% --- Fuel & Spread Parameters ---
p_tree = 0.75;                 % Overall probability of a cell having a tree
p_pine_ratio = 0.6;            % 60% of trees are Pine, 40% are Hardwood
p_spread_pine_base = 0.75;     % Base spread probability for Pine
p_spread_hardwood_base = 0.55; % Base spread probability for Hardwood

% --- Atmospheric Parameters (Simulated Dry Izmir Conditions) ---
wind_direction_deg = 30; % Wind blowing FROM the North-Northeast (0=North, 90=East)
wind_speed_ms = 7.0;     % Wind speed in meters per second
v_sensitivity = 0.04;    % Tuning constant for wind bias
humidity = 0.2;          % Low humidity (Simulating Drought/High Risk)
humidity_sensitivity = 0.4; 
wind_factor = 0.5;       % Multiplier for upwind spread

% --- Topography Parameters ---
slope_bias = 0.2;        % Maximum p_spread adjustment due to topography

% --- Dynamic Calculation of Global Bias/Factors ---
wind_bias = wind_speed_ms * v_sensitivity; 
humidity_dampening_factor = 1 - humidity * humidity_sensitivity; 
% Calculation: 1 - (0.2 * 0.4) = 0.92 (92% spread efficiency due to low humidity)


%==========================================================================
% INITIALIZE LATTICE (SEA GENERATION, FUEL, & TOPOGRAPHY)
%==========================================================================

% 1. Create coordinate grids (R=row, C=column)
[R, C] = meshgrid(1:N, 1:N);

% 2. Initialize Forest Grid (Start everything as Ash)
forest = ones(N) * STATE_ASH; 

% 3. Generate the Crescent Sea Boundary
Center_X = -60;      % Center is farther outside the left edge
Center_Y = N / 2;    
Radius = N * 0.55;   % Radius is reduced to 55% of the grid size

% Calculate the distance of every cell (R, C) from the center point
Distance = sqrt((R - Center_Y).^2 + (C - Center_X).^2);

% Define the Sea region: any cell within the calculated radius
SeaSites = (Distance <= Radius); 

% Set the Sea region to the new STATE_SEA (6)
forest(SeaSites) = STATE_SEA;

% 4. Create Simulated Topography (Slope gradient from West to East)
Slope = C / N; % Slope goes from 0 (West edge) to 1 (East edge)

% 5. Populate the remaining Land area with Trees (Hardwood/Pine)
LandSites = (forest ~= STATE_SEA); 
TreeSites = LandSites & (rand(N) < p_tree); 

forest(TreeSites) = STATE_TREE_HARDWOOD; 
PineSites = (forest == STATE_TREE_HARDWOOD) & (rand(N) < p_pine_ratio);
forest(PineSites) = STATE_TREE_PINE;

% 6. Ignite fire at ONE single random site (Must be on land)
r_start = randi(N);
c_start = randi(N);
while forest(r_start, c_start) ~= STATE_TREE_PINE && forest(r_start, c_start) ~= STATE_TREE_HARDWOOD
    r_start = randi(N);
    c_start = randi(N);
end
forest(r_start, c_start) = STATE_BURNING_1; 

% 7. Visualization Setup
figure(3);
set(gcf, 'Position', [100, 100, 700, 700]); 
cmap = [0 0 0;       % 1: BLACK (Ash/Cleared)
        0 0.7 0;     % 2: Green (Hardwood)
        0 0.5 0;     % 3: Dark Green (Pine) 
        1 0 0;       % 4: Red (Burning 1)
        0.8 0 0;     % 5: Dark Red (Burning 2)
        0 0.4 0.8];  % 6: Bright Blue (Sea)
colormap(cmap);

%==========================================================================
% FIRE PROPAGATION LOOP
%==========================================================================
for step = 1:max_steps
    
    new_forest = forest;
    
    % --- STEP 1: FIRE SPREAD ---
    [row, col] = find(forest == STATE_BURNING_1 | forest == STATE_BURNING_2);
    
    % Check if fire is extinguished
    if isempty(row)
        fprintf('Fire has completely died out at step %d.\n', step);
        break;
    end
    
    for i = 1:numel(row)
        r = row(i);
        c = col(i);
        
        possible_neighbors = [r-1, c; r+1, c; r, c-1; r, c+1];
        
        for j = 1:size(possible_neighbors, 1)
            nr = possible_neighbors(j, 1);
            nc = possible_neighbors(j, 2);
            
            if nr >= 1 && nr <= N && nc >= 1 && nc <= N
                
                is_pine = (forest(nr, nc) == STATE_TREE_PINE);
                is_hardwood = (forest(nr, nc) == STATE_TREE_HARDWOOD);
                
                % Fire only spreads to trees (States 2 or 3)
                if is_pine || is_hardwood
                    
                    % 1. Determine Base Probability (Fuel Heterogeneity)
                    if is_pine
                        p_spread_base = p_spread_pine_base;
                    else % Hardwood
                        p_spread_base = p_spread_hardwood_base;
                    end

                    % 2. Apply Global Humidity Dampening
                    p_spread_base = p_spread_base * humidity_dampening_factor;

                    % 3. Apply Wind Adjustment ---
                    
                    dr = nr - r; 
                    dc = nc - c; 
                    p_adj = p_spread_base; 

                    % Calculate Wind Effect (Bias) - Wind is FROM wind_direction_deg
                    if (wind_direction_deg >= 315 || wind_direction_deg < 45) && dr == -1 
                        p_adj = p_adj + wind_bias; % Downwind (North)
                    elseif (wind_direction_deg >= 135 && wind_direction_deg < 225) && dr == 1 
                        p_adj = p_adj * wind_factor; % Upwind (South)
                    elseif (wind_direction_deg >= 45 && wind_direction_deg < 135) && dc == 1
                        p_adj = p_adj + wind_bias; % Downwind (East)
                    elseif (wind_direction_deg >= 225 && wind_direction_deg < 315) && dc == -1
                        p_adj = p_adj * wind_factor; % Upwind (West)
                    end
                    
                    % 4. Apply Topography Adjustment ---
                    
                    current_slope = Slope(r, c);
                    neighbor_slope = Slope(nr, nc);
                    
                    if neighbor_slope > current_slope 
                        p_topo_adj = slope_bias * (neighbor_slope - current_slope); 
                        p_adj = p_adj + p_topo_adj; % Uphill: faster
                    elseif neighbor_slope < current_slope
                        p_topo_adj = slope_bias * (current_slope - neighbor_slope); 
                        p_adj = p_adj - p_topo_adj; % Downhill: slower
                    end

                    % 5. Clamp probability between 0 and 1
                    p_adj = min(1.0, max(0.0, p_adj));
                    
                    % 6. The final ignition check
                    if rand() < p_adj
                        new_forest(nr, nc) = STATE_BURNING_1; 
                    end
                end
            end
        end
    end

    % --- STEP 2: STATE AGING (2-Step Burn Duration) ---
    
    % Burning 1 (4) ages to Burning 2 (5)
    burning_1_indices = (forest == STATE_BURNING_1);
    new_forest(burning_1_indices) = STATE_BURNING_2;
    
    % Burning 2 (5) turns to Ash (1)
    burning_2_indices = (forest == STATE_BURNING_2);
    new_forest(burning_2_indices) = STATE_ASH;

    % Update the forest state
    forest = new_forest;

    % --- Visualization and Animation ---
    imagesc(forest); 
    title(sprintf('Izmir Fire Simulation | Step %d (Wind: %d^{\\circ}, N=%d)', step, wind_direction_deg, N));
    axis equal;
    axis tight;
    axis off;
    drawnow;
    pause(delay);
end

if step == max_steps
    fprintf('Simulation reached maximum steps (%d). Untouched trees remain green.\n', max_steps);
end
disp('Simulation finished.');