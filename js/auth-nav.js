import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY } from './supabase-config.js';

if (SUPABASE_URL && SUPABASE_PUBLISHABLE_KEY) {
  const supabase = createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY);
  const nav = document.querySelector('header nav');
  const loginLink = nav?.querySelector('a[href="login.html"]');

  if (nav && loginLink) {
    const { data: { user } } = await supabase.auth.getUser();
    if (user) {
      const { data: profile } = await supabase.from('profiles').select('role').eq('id', user.id).single();
      const isAdmin = profile?.role === 'admin';
      const destination = isAdmin ? 'admin.html' : 'user.html';
      loginLink.href = destination;
      loginLink.textContent = isAdmin ? 'Admin' : 'My account';
      loginLink.removeAttribute('aria-current');
      loginLink.classList.remove('active');
      if (window.location.pathname.endsWith('/login.html')) {
        window.location.replace(destination);
      }

      const isPrivatePage = /\/(admin|admin-orders|user)\.html$/.test(window.location.pathname);
      if (!isPrivatePage) {
        const signOutLink = document.createElement('a');
        signOutLink.href = '#sign-out';
        signOutLink.textContent = 'Sign out';
        signOutLink.addEventListener('click', async (event) => {
          event.preventDefault();
          const { error } = await supabase.auth.signOut();
          if (error) return;
          window.location.reload();
        });
        nav.append(signOutLink);
      }
    }
  }
}
