BEGIN;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'servo-order-attachments',
  'servo-order-attachments',
  false,
  20971520,
  ARRAY['image/jpeg', 'image/png', 'image/webp', 'audio/wav']::text[]
)
ON CONFLICT (id) DO UPDATE SET
  public = false,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

CREATE TABLE public.order_attachments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL REFERENCES public.orders(id) ON DELETE RESTRICT,
  uploader_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  attachment_kind text NOT NULL CHECK (attachment_kind IN ('image', 'voice')),
  object_path text NOT NULL UNIQUE,
  content_type text NOT NULL CHECK (content_type IN ('image/jpeg', 'image/png', 'image/webp', 'audio/wav')),
  byte_size bigint NOT NULL CHECK (byte_size BETWEEN 1 AND 20971520),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (
    (attachment_kind = 'image' AND content_type LIKE 'image/%' AND byte_size <= 10485760)
    OR (attachment_kind = 'voice' AND content_type = 'audio/wav')
  )
);

ALTER TABLE public.order_attachments ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.order_attachments FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.order_attachments TO authenticated;

CREATE POLICY order_attachments_select_participants ON public.order_attachments
FOR SELECT TO authenticated
USING (
  private.is_active()
  AND (
    private.user_owns_order(order_id)
    OR EXISTS (
      SELECT 1 FROM public.orders AS o
      WHERE o.id = order_attachments.order_id
        AND o.professional_id = auth.uid()
        AND private.has_role('professional')
    )
  )
);

CREATE POLICY servo_order_attachments_select ON storage.objects
FOR SELECT TO authenticated
USING (
  bucket_id = 'servo-order-attachments'
  AND name ~ '^[0-9a-fA-F-]{36}/[0-9a-fA-F-]{36}[.](jpg|jpeg|png|webp|wav)$'
  AND private.is_active()
  AND EXISTS (
    SELECT 1 FROM public.orders AS o
    WHERE o.id = split_part(name, '/', 1)::uuid
      AND (o.customer_id = auth.uid() OR o.professional_id = auth.uid())
  )
);

CREATE POLICY servo_order_attachments_insert ON storage.objects
FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'servo-order-attachments'
  AND name ~ '^[0-9a-fA-F-]{36}/[0-9a-fA-F-]{36}[.](jpg|jpeg|png|webp|wav)$'
  AND private.is_active()
  AND EXISTS (
    SELECT 1 FROM public.orders AS o
    WHERE o.id = split_part(name, '/', 1)::uuid
      AND (
        (o.customer_id = auth.uid() AND private.has_role('customer'))
        OR (o.professional_id = auth.uid() AND private.has_role('professional'))
      )
  )
);

CREATE OR REPLACE FUNCTION public.register_order_attachment(
  p_order_id uuid,
  p_attachment_kind text,
  p_object_path text,
  p_content_type text,
  p_byte_size bigint
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_attachment_id uuid;
BEGIN
  IF NOT private.is_active() THEN
    RAISE EXCEPTION 'Active account required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id;
  IF NOT FOUND OR NOT (
    (v_order.customer_id = auth.uid() AND private.has_role('customer'))
    OR (v_order.professional_id = auth.uid() AND private.has_role('professional'))
  ) THEN
    RAISE EXCEPTION 'Order participant required' USING ERRCODE = '42501';
  END IF;
  IF p_object_path IS NULL
    OR split_part(p_object_path, '/', 1) <> p_order_id::text
    OR p_object_path !~ '^[0-9a-fA-F-]{36}/[0-9a-fA-F-]{36}[.](jpg|jpeg|png|webp|wav)$'
    OR NOT EXISTS (
      SELECT 1 FROM storage.objects AS so
      WHERE so.bucket_id = 'servo-order-attachments' AND so.name = p_object_path
    ) THEN
    RAISE EXCEPTION 'Uploaded object does not match this order' USING ERRCODE = '22023';
  END IF;
  IF p_attachment_kind NOT IN ('image', 'voice')
    OR p_content_type NOT IN ('image/jpeg', 'image/png', 'image/webp', 'audio/wav')
    OR p_byte_size IS NULL OR p_byte_size < 1 OR p_byte_size > 20971520
    OR (p_attachment_kind = 'image' AND (p_content_type NOT LIKE 'image/%' OR p_byte_size > 10485760))
    OR (p_attachment_kind = 'voice' AND p_content_type <> 'audio/wav') THEN
    RAISE EXCEPTION 'Unsupported attachment type or size' USING ERRCODE = '22023';
  END IF;
  INSERT INTO public.order_attachments
    (order_id, uploader_id, attachment_kind, object_path, content_type, byte_size)
  VALUES
    (p_order_id, auth.uid(), p_attachment_kind, p_object_path, p_content_type, p_byte_size)
  RETURNING id INTO v_attachment_id;
  RETURN v_attachment_id;
END;
$$;

REVOKE ALL ON FUNCTION public.register_order_attachment(uuid, text, text, text, bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_order_attachment(uuid, text, text, text, bigint) TO authenticated;

COMMIT;
