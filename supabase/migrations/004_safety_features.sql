-- ShareTrip safety features: private emergency contacts and incident reporting.
-- Safe to apply to an existing project where these tables already exist.

CREATE TABLE IF NOT EXISTS public.incident_reports (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    reporter_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    ride_request_id uuid REFERENCES public.ride_requests(id) ON DELETE SET NULL,
    incident_type text NOT NULL CHECK (
        incident_type IN ('accident', 'harassment', 'safety_concern', 'vehicle_issue', 'other')
    ),
    description text NOT NULL CHECK (length(trim(description)) BETWEEN 5 AND 5000),
    location_address text,
    latitude double precision,
    longitude double precision,
    status text NOT NULL DEFAULT 'submitted' CHECK (
        status IN ('submitted', 'under_review', 'resolved', 'dismissed')
    ),
    admin_notes text,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS incident_reports_reporter_idx
    ON public.incident_reports(reporter_id, created_at DESC);
CREATE INDEX IF NOT EXISTS incident_reports_status_idx
    ON public.incident_reports(status, created_at DESC);

CREATE TABLE IF NOT EXISTS public.emergency_contacts (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    contact_name text NOT NULL CHECK (length(trim(contact_name)) BETWEEN 1 AND 100),
    relationship text,
    phone_number text NOT NULL,
    is_primary boolean NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS emergency_contacts_user_idx
    ON public.emergency_contacts(user_id);

ALTER TABLE public.incident_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.emergency_contacts ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users submit own incident reports" ON public.incident_reports;
CREATE POLICY "Users submit own incident reports"
    ON public.incident_reports FOR INSERT TO authenticated
    WITH CHECK (reporter_id = auth.uid());

DROP POLICY IF EXISTS "Users view own incident reports" ON public.incident_reports;
CREATE POLICY "Users view own incident reports"
    ON public.incident_reports FOR SELECT TO authenticated
    USING (
        reporter_id = auth.uid()
        OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin')
    );

DROP POLICY IF EXISTS "Admins manage incident reports" ON public.incident_reports;
CREATE POLICY "Admins manage incident reports"
    ON public.incident_reports FOR UPDATE TO authenticated
    USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin'))
    WITH CHECK (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin'));

DROP POLICY IF EXISTS "Users manage own emergency contacts" ON public.emergency_contacts;
CREATE POLICY "Users manage own emergency contacts"
    ON public.emergency_contacts FOR ALL TO authenticated
    USING (user_id = auth.uid())
    WITH CHECK (user_id = auth.uid());

GRANT SELECT, INSERT, UPDATE ON public.incident_reports TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.emergency_contacts TO authenticated;
