function penalty = check_constraints(solution, params)
    % 检查约束并返回惩罚值
    
    penalty = 0;
    M = params.M;  % 大惩罚系数
    
    A = solution.A;
    Pg_plan = solution.Pg_plan;
    N_G = params.N_G;
    
    % 1. 检查反对称性
    for i = 1:N_G
        for j = i+1:N_G
            if abs(A(i,j) + A(j,i)) > 1e-6
                penalty = penalty + M * abs(A(i,j) + A(j,i));
            end
        end
    end
    
    % 2. 检查交易量限制
    trade_violation = max(0, abs(A(:)) - params.A_max);
    penalty = penalty + M * sum(trade_violation);
    
    % 3. 检查计划出力上下限
    Pg_min = params.Pg_min;
    Pg_max = params.Pg_max;
    
    lower_viol = max(0, Pg_min - Pg_plan);
    upper_viol = max(0, Pg_plan - Pg_max);
    
    penalty = penalty + M * (sum(lower_viol) + sum(upper_viol));
end