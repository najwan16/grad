import './globals.css'
import './soft-ui.css'
import {Plus_Jakarta_Sans} from 'next/font/google'

const plusJakartaSans=Plus_Jakarta_Sans({subsets:['latin'],display:'swap',variable:'--font-plus-jakarta'})
export const metadata={title:"Najwan’s Grad Journey",description:"Persiapan Fast Track, TOEFL dan TPA"}
export default function Layout({children}:{children:React.ReactNode}){return <html lang="id" className={plusJakartaSans.variable}><body>{children}</body></html>}
