import {server} from '@/lib/server'
import Journey from './journey'
export const dynamic='force-dynamic'
export default async function Page(){if(!process.env.NEXT_PUBLIC_SUPABASE_URL||!process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY)return <Journey profile={null} configured={false}/>;const s=await server();const {data:{user}}=await s.auth.getUser();let profile=null;if(user){const {data}=await s.from('profiles').select('id,full_name,role').eq('id',user.id).single();profile=data}return <Journey profile={profile} configured/>}
