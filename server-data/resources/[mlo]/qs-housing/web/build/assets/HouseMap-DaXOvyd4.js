const __vite__mapDeps=(i,m=__vite__mapDeps,d=(m.f||(m.f=["./HouseMarkers-DvLJTAxO.js","./jsx-runtime-B-hcVAMW.js","./react-BUsYcXLe.js","./useTranslation-M6VvBrmD.js","./shim-AO0XzoQ1.js","./stores-V5bo72uV.js","./Popup-zuSaC1pL.js","./react-dom-sF8Euvcq.js"])))=>i.map(i=>d[i]);
import{a as e,n as t,t as n}from"./jsx-runtime-B-hcVAMW.js";import{t as r}from"./preload-helper-HclGiUj8.js";import{t as i}from"./useTranslation-M6VvBrmD.js";import{a,i as o,n as s,o as c,r as l,s as u,t as d}from"./Popup-zuSaC1pL.js";var f=e(t(),1);function p(){return u().map}function m(e){let t=p();return(0,f.useEffect)(function(){return t.on(e),function(){t.off(e)}},[t,e]),t}var h=e(o(),1);function g({bounds:e,boundsOptions:t,center:n,children:r,className:i,id:o,placeholder:s,style:l,whenReady:u,zoom:d,...p},m){let[g]=(0,f.useState)({className:i,id:o,style:l}),[_,v]=(0,f.useState)(null),y=(0,f.useRef)(void 0);(0,f.useImperativeHandle)(m,()=>_?.map??null,[_]);let b=(0,f.useCallback)(r=>{if(r!==null&&!y.current){let i=new h.Map(r,p);y.current=i,n!=null&&d!=null?i.setView(n,d):e!=null&&i.fitBounds(e,t),u!=null&&i.whenReady(u),v(c(i))}},[]);(0,f.useEffect)(()=>()=>{_?.map.remove()},[_]);let x=_?f.createElement(a,{value:_},r):s??null;return f.createElement(`div`,{...g,ref:b},x)}var _=(0,f.forwardRef)(g),v=l(function(e){return new h.Control.Zoom(e)}),y=n(),b=(0,f.lazy)(()=>r(()=>import(`./HouseMarkers-DvLJTAxO.js`),__vite__mapDeps([0,1,2,3,4,5,6,7]),import.meta.url)),x=()=>h.default.divIcon({className:`player-marker`,html:`
            <div class="relative -z-10">
                <div class="absolute -inset-2 bg-green-400/30 rounded-full animate-ping"></div>
                <div class="relative w-6 h-6 bg-green-500 border-2 border-white rounded-full shadow-lg flex items-center justify-center">
                    <svg class="w-3 h-3 text-white" fill="currentColor" viewBox="0 0 20 20">
                        <path fill-rule="evenodd" d="M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z" clip-rule="evenodd" />
                    </svg>
                </div>
            </div>
        `,iconSize:[24,24],iconAnchor:[12,12],popupAnchor:[0,-12]}),S=[[-3e3,-3e3],[8e3,8e3]],C=[-119.43,58.84],w=1.421;function T({center:e,zoom:t}){let n=p(),r=(e,t)=>[C[0]+w/100*t,C[1]+w/100*e];return(0,f.useEffect)(()=>{if(e&&e[0]!==0&&e[1]!==0&&!isNaN(e[0])&&!isNaN(e[1])){let i=r(e[1],e[0]);n.setView(i,t,{animate:!0,duration:.5})}},[e,t,n]),null}function E({houses:e,onVisibleHousesChange:t}){let n=p(),[r,i]=(0,f.useState)(e),a=(0,f.useRef)(void 0),o=(e,t)=>[C[0]+w/100*t,C[1]+w/100*e],s=(0,f.useCallback)(()=>{a.current&&window.clearTimeout(a.current),a.current=window.setTimeout(()=>{let r=n.getBounds();if(n.getZoom()<=3){i(e),t(e);return}let a=e.filter(e=>{let t=o(e.coords.x,e.coords.y);return r.contains(t)});i(a),t(a)},100)},[e,n,t]);return m({moveend:s,zoomend:s}),(0,f.useEffect)(()=>(s(),()=>{a.current&&window.clearTimeout(a.current)}),[s]),null}var D=3;function O({houses:e,selectedHouse:t,onSelectHouse:n,center:r,zoom:a,playerCoords:o}){let{t:c}=i(),l=(0,f.useRef)(null),[u,p]=(0,f.useState)(e),m=(0,f.useCallback)((e,t)=>[C[0]+w/100*t,C[1]+w/100*e],[]),g=(0,f.useMemo)(()=>o?m(o.x,o.y):null,[o,m]),O=(0,f.useMemo)(()=>x(),[]),k=(0,f.useMemo)(()=>h.default.tileLayer(`https://s.rsg.sc/sc/images/games/GTAV/map/game/{z}/{x}/{y}.jpg`,{maxZoom:7,minZoom:D,bounds:h.default.latLngBounds(h.default.latLng(0,128),h.default.latLng(-192,0))}),[]),A=h.default.CRS.Simple,j=(0,f.useCallback)(e=>{p(e)},[]);return(0,f.useEffect)(()=>{p(e)},[e]),(0,f.useEffect)(()=>()=>{if(l.current)try{l.current.eachLayer(e=>{l.current?.removeLayer(e)}),l.current.off(),l.current.remove(),l.current=null}catch(e){console.warn(`Error destroying map:`,e)}},[]),(0,y.jsxs)(`div`,{className:`relative w-full h-full bg-slate-900`,children:[(0,y.jsxs)(`div`,{className:`absolute top-4 left-4 z-[1000] bg-slate-900/90 backdrop-blur-sm rounded-lg px-4 py-2 border border-slate-700/50`,children:[(0,y.jsxs)(`h3`,{className:`text-sm font-medium text-white flex items-center gap-2`,children:[(0,y.jsxs)(`svg`,{className:`w-4 h-4 text-cyan-400`,fill:`none`,viewBox:`0 0 24 24`,stroke:`currentColor`,children:[(0,y.jsx)(`path`,{strokeLinecap:`round`,strokeLinejoin:`round`,strokeWidth:2,d:`M17.657 16.657L13.414 20.9a1.998 1.998 0 01-2.827 0l-4.244-4.243a8 8 0 1111.314 0z`}),(0,y.jsx)(`path`,{strokeLinecap:`round`,strokeLinejoin:`round`,strokeWidth:2,d:`M15 11a3 3 0 11-6 0 3 3 0 016 0z`})]}),c(`housebrowser.map.title`)]}),(0,y.jsx)(`p`,{className:`text-xs text-slate-400 mt-1`,children:u.length<e.length?c(`housebrowser.map.showing`,{count:u.length})+` / ${e.length}`:c(`housebrowser.map.showing`,{count:e.length})})]}),(0,y.jsxs)(`div`,{className:`absolute bottom-4 left-4 z-[1000] bg-slate-900/90 backdrop-blur-sm rounded-lg px-4 py-3 border border-slate-700/50`,children:[(0,y.jsx)(`p`,{className:`text-xs font-medium text-slate-300 mb-2`,children:c(`housebrowser.map.legend`)}),(0,y.jsxs)(`div`,{className:`space-y-1.5`,children:[(0,y.jsxs)(`div`,{className:`flex items-center gap-2 text-xs text-slate-400`,children:[(0,y.jsx)(`div`,{className:`w-3 h-3 rounded-full bg-cyan-400`}),(0,y.jsx)(`span`,{children:c(`housebrowser.map.for_sale`)})]}),(0,y.jsxs)(`div`,{className:`flex items-center gap-2 text-xs text-slate-400`,children:[(0,y.jsx)(`div`,{className:`w-3 h-3 rounded-full bg-orange-400`}),(0,y.jsx)(`span`,{children:c(`housebrowser.map.player_selling`)})]}),(0,y.jsxs)(`div`,{className:`flex items-center gap-2 text-xs text-slate-400`,children:[(0,y.jsx)(`div`,{className:`w-3 h-3 rounded-full bg-indigo-400`}),(0,y.jsx)(`span`,{children:c(`housebrowser.map.agency_listing`)})]}),(0,y.jsxs)(`div`,{className:`flex items-center gap-2 text-xs text-slate-400`,children:[(0,y.jsx)(`div`,{className:`w-3 h-3 rounded-full bg-amber-400`}),(0,y.jsx)(`span`,{children:c(`housebrowser.map.for_rent`)})]}),(0,y.jsxs)(`div`,{className:`flex items-center gap-2 text-xs text-slate-400`,children:[(0,y.jsx)(`div`,{className:`w-3 h-3 rounded-full bg-red-400`}),(0,y.jsx)(`span`,{children:c(`housebrowser.map.sold`)})]}),(0,y.jsxs)(`div`,{className:`flex items-center gap-2 text-xs text-slate-400`,children:[(0,y.jsx)(`div`,{className:`w-3 h-3 rounded-full bg-blue-400`}),(0,y.jsx)(`span`,{children:c(`housebrowser.map.selected`)})]}),(0,y.jsxs)(`div`,{className:`flex items-center gap-2 text-xs text-slate-400`,children:[(0,y.jsx)(`div`,{className:`w-3 h-3 rounded-full bg-green-500 border border-white`}),(0,y.jsx)(`span`,{children:c(`housebrowser.map.your_location`)})]})]})]}),(0,y.jsxs)(_,{center:[-119.43,58.84],maxBoundsViscosity:1,preferCanvas:!0,zoom:D,minZoom:D,maxZoom:7,maxBounds:S,zoomControl:!1,layers:[k],crs:A,className:`w-full h-full`,style:{background:`#0f172a`},ref:l,children:[(0,y.jsx)(v,{position:`topright`}),(0,y.jsx)(T,{center:r,zoom:a}),(0,y.jsx)(E,{houses:e,onVisibleHousesChange:j}),(0,y.jsx)(f.Suspense,{fallback:null,children:(0,y.jsx)(b,{houses:u,selectedHouse:t,onSelectHouse:n})}),g&&(0,y.jsx)(s,{position:g,icon:O,zIndexOffset:0,children:(0,y.jsx)(d,{children:(0,y.jsx)(`div`,{className:`min-w-[60px] p-0`,children:(0,y.jsx)(`div`,{className:`bg-slate-800 rounded-lg overflow-hidden p-2`,children:(0,y.jsx)(`p`,{className:`text-sm font-medium text-blue-400`,children:c(`housebrowser.map.your_location`)})})})})})]}),(0,y.jsx)(`style`,{children:`
                .leaflet-popup-content-wrapper {
                    background: transparent !important;
                    box-shadow: none !important;
                    padding: 0 !important;
                }
                .leaflet-popup-content {
                    margin: 0 !important;
                }
                .leaflet-popup-tip {
                    background: #1e293b !important;
                }
                .custom-house-marker {
                    background: transparent !important;
                    border: none !important;
                }
                .leaflet-control-zoom {
                    border: none !important;
                    background: rgba(15, 23, 42, 0.9) !important;
                    border-radius: 8px !important;
                    overflow: hidden !important;
                }
                .leaflet-control-zoom a {
                    background: transparent !important;
                    color: #94a3b8 !important;
                    border: none !important;
                    border-bottom: 1px solid rgba(71, 85, 105, 0.5) !important;
                }
                .leaflet-control-zoom a:last-child {
                    border-bottom: none !important;
                }
                .leaflet-control-zoom a:hover {
                    background: rgba(34, 211, 238, 0.1) !important;
                    color: #22d3ee !important;
                }
                .leaflet-control-attribution {
                    display: none !important;
                }
                .player-marker {
                    background: transparent !important;
                    border: none !important;
                }
                @keyframes ping {
                    75%, 100% {
                        transform: scale(2);
                        opacity: 0;
                    }
                }
                .animate-ping {
                    animation: ping 1.5s cubic-bezier(0, 0, 0.2, 1) infinite;
                }
            `})]})}var k=(0,f.memo)(O);export{k as default};