import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })

  try {
    const body = await req.json()
    const { action, phone, first_name, last_name, otp, password } = body

    const supabaseAdmin = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
    )

    if (action === 'request') {
      const generatedOtp = Math.floor(100000 + Math.random() * 900000).toString();

      await supabaseAdmin.from('pending_otps').upsert({
        phone: phone, 
        otp_code: generatedOtp,
        first_name: first_name,
        last_name: last_name ?? ''
      });

      return new Response(JSON.stringify({ dev_otp: generatedOtp }), { 
        headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 200 
      });
    }

    if (action === 'confirm') {
      const { data: pending } = await supabaseAdmin.from('pending_otps').select('*').eq('phone', phone).eq('otp_code', otp).single();
      if (!pending) throw new Error('Invalid Code');

      // 🚀 THE FIX: Separate the Database format from the Email format
      const rawNumber = phone.replace('+237', '').trim(); 
      
      // 1. Exactly what you want in your Database Profile: (+237) 677123456
      const formattedProfilePhone = `(+237) ${rawNumber}`; 
      
      // 2. A clean, valid email that Supabase won't reject: user_237677123456@safetiding.auth
      const systemEmail = `user_237${rawNumber}@safetiding.auth`; 
      const userPassword = password || `Sd_Pass_${rawNumber}`;

      const { data: authUser, error: authError } = await supabaseAdmin.auth.admin.createUser({
        email: systemEmail, 
        password: userPassword, 
        email_confirm: true,
        user_metadata: { phone: formattedProfilePhone }
      });

      let finalId = authUser.user?.id;

      if (authError && authError.status === 422) {
        const { data: list } = await supabaseAdmin.auth.admin.listUsers();
        finalId = list.users.find(u => u.email === systemEmail)?.id;
      } else if (authError) {
        throw authError; // This is what was crashing and sending an error to your app!
      }

      if (finalId) {
        await supabaseAdmin.from('profiles').upsert({
          id: finalId, 
          full_name: `${first_name} ${last_name}`.trim(),
          phone_number: formattedProfilePhone // 🚀 Saved as (+237) 677...
        });

        await supabaseAdmin.from('pending_otps').delete().eq('phone', phone);

        return new Response(
          JSON.stringify({ 
            message: 'Success', 
            sys_id: systemEmail, 
            sys_pw: userPassword 
          }), 
          { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 200 }
        );
      }
    }
  } catch (error: any) {
    return new Response(JSON.stringify({ error: error.message }), { 
      headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 400 
    });
  }
});