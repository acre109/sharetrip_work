-- Per-account saved destinations. Coordinates are optional until map pin editing is connected.
CREATE TABLE IF NOT EXISTS public.saved_places (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    label text NOT NULL CHECK (length(trim(label)) BETWEEN 1 AND 60),
    address text NOT NULL CHECK (length(trim(address)) BETWEEN 1 AND 500),
    latitude double precision,
    longitude double precision,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS saved_places_user_idx
    ON public.saved_places(user_id, created_at);
ALTER TABLE public.saved_places ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users manage own saved places" ON public.saved_places;
CREATE POLICY "Users manage own saved places"
    ON public.saved_places FOR ALL TO authenticated
    USING (user_id = auth.uid())
    WITH CHECK (user_id = auth.uid());
GRANT SELECT, INSERT, UPDATE, DELETE ON public.saved_places TO authenticated;
