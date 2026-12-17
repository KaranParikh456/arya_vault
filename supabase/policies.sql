CREATE POLICY "members can read parts"
ON parts
FOR SELECT
TO AUTHENTICATED 
USING (TRUE);

CREATE POLICY "members can add parts"
ON parts
FOR INSERT
TO AUTHENTICATED
WITH CHECK (TRUE);

CREATE POLICY "members can edit parts"
ON parts
FOR UPDATE 
TO AUTHENTICATED 
USING (TRUE)
WITH CHECK (TRUE);

CREATE POLICY "edit profile"
ON profiles
FOR UPDATE
TO AUTHENTICATED 
USING (id = auth.uid())
WITH CHECK (id = auth.uid());

CREATE POLICY "members add the version details"
ON part_versions
FOR INSERT
TO AUTHENTICATED
WITH CHECK (author = auth.uid());

CREATE POLICY "members can view version details"
ON part_versions
FOR SELECT
TO AUTHENTICATED 
USING (TRUE);

GRANT SELECT, INSERT, UPDATE ON parts TO authenticated;
GRANT SELECT, INSERT ON part_versions TO authenticated;
GRANT SELECT, UPDATE ON profiles TO authenticated;