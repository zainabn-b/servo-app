BEGIN;

DROP POLICY IF EXISTS reviews_select_authenticated ON public.reviews;
CREATE POLICY reviews_select_authenticated ON public.reviews
FOR SELECT TO authenticated USING (
  private.is_active() AND (
    private.has_role('customer') OR professional_id=auth.uid() OR private.is_admin()
  )
);

COMMIT;
