import{a as e,n as t,t as n}from"./jsx-runtime-B-hcVAMW.js";import{n as r}from"./react-BUsYcXLe.js";import{t as i}from"./useTranslation-M6VvBrmD.js";import{n as a}from"./stores-V5bo72uV.js";import{i as o,n as s,t as c}from"./Popup-zuSaC1pL.js";var l=e(t(),1),u=e(o(),1),d=n(),f=[-119.43,58.84],p=1.421,m=new Map,h=(e,t,n)=>{let r=`${e}-${t}-${n}`;if(m.has(r))return m.get(r);let i=`#22d3ee`;t&&n!==`rentable`&&n!==`player_selling`&&n!==`agency_listing`?i=`#ef4444`:n===`rentable`?i=`#f59e0b`:n===`player_selling`?i=`#f97316`:n===`agency_listing`&&(i=`#6366f1`),e&&(i=`#3b82f6`);let a=u.default.divIcon({className:`custom-house-marker`,html:`
            <div style="
                width: 32px;
                height: 32px;
                background: ${i};
                border: 3px solid white;
                border-radius: 50% 50% 50% 0;
                transform: rotate(-45deg);
                box-shadow: 0 4px 12px rgba(0,0,0,0.4);
                display: flex;
                align-items: center;
                justify-content: center;
                transition: all 0.2s ease;
            ">
                <svg style="transform: rotate(45deg); width: 16px; height: 16px; color: white;" viewBox="0 0 24 24" fill="currentColor">
                    <path d="M10 20v-6h4v6h5v-8h3L12 3 2 12h3v8z"/>
                </svg>
            </div>
        `,iconSize:[32,32],iconAnchor:[16,32],popupAnchor:[0,-32]});return m.set(r,a),a};function g({houses:e,selectedHouse:t,onSelectHouse:n}){let{t:o}=i(),u=r(a),m=(0,l.useCallback)(e=>new Intl.NumberFormat(u?.intl?.locales||`en-US`,{style:`currency`,currency:`USD`,maximumFractionDigits:0,...u?.intl?.options}).format(e),[u]),g=(0,l.useCallback)((e,t)=>[f[0]+p/100*t,f[1]+p/100*e],[]),_=(0,l.useMemo)(()=>e.map(e=>{let n=g(e.coords.x,e.coords.y),r=t?.id===e.id;return{house:e,position:n,icon:h(r,e.owned,e.sellType),isSelected:r}}),[e,t,g]);return(0,d.jsx)(d.Fragment,{children:_.map(({house:e,position:t,icon:r,isSelected:i})=>(0,d.jsx)(s,{position:t,icon:r,eventHandlers:{click:()=>n(e)},children:(0,d.jsx)(c,{className:`house-popup`,closeButton:!1,children:(0,d.jsx)(`div`,{className:`min-w-[60px] p-0`,children:(0,d.jsxs)(`div`,{className:`bg-slate-800 rounded-lg overflow-hidden`,children:[e.photos?.[0]&&(0,d.jsx)(`img`,{src:e.photos[0],alt:e.name,className:`w-full h-24 object-cover`}),(0,d.jsxs)(`div`,{className:`p-3`,children:[(0,d.jsx)(`h4`,{className:`font-semibold text-white text-sm`,children:e.name}),(0,d.jsx)(`p`,{className:`text-xs text-slate-400 truncate`,children:e.address}),(0,d.jsxs)(`div`,{className:`flex items-center justify-between mt-2`,children:[(0,d.jsx)(`span`,{className:`text-xs px-2 py-0.5 rounded ${e.owned&&e.sellType!==`rentable`&&e.sellType!==`player_selling`&&e.sellType!==`agency_listing`?`bg-red-500/20 text-red-400`:e.sellType===`rentable`?`bg-amber-500/20 text-amber-400`:e.sellType===`player_selling`?`bg-orange-500/20 text-orange-400`:e.sellType===`agency_listing`?`bg-indigo-500/20 text-indigo-400`:`bg-cyan-500/20 text-cyan-400`}`,children:e.owned&&e.sellType!==`rentable`&&e.sellType!==`player_selling`&&e.sellType!==`agency_listing`?o(`housebrowser.sold`):e.sellType===`rentable`?o(`housebrowser.for_rent`):e.sellType===`player_selling`?o(`housebrowser.sold_by_player`):e.sellType===`agency_listing`?o(`housebrowser.sold_by_agency`):o(`housebrowser.for_sale`)}),(0,d.jsx)(`span`,{className:`font-bold text-cyan-400 text-sm`,children:m(e.price)})]})]})]})})})},e.id))})}var _=(0,l.memo)(g);export{_ as default};