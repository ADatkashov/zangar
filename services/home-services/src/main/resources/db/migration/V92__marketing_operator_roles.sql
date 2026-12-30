-- Marketing operator roles (ADR-016 amendment). Expand-only: the set of allowed roles grows, no row changes.
ALTER TABLE control_operator DROP CONSTRAINT control_operator_role_check;
ALTER TABLE control_operator ADD CONSTRAINT control_operator_role_check CHECK (role IN (
    'super_admin', 'support', 'finance', 'catalog', 'analyst', 'marketing_admin', 'marketing_manager', 'marketing_analyst'));
