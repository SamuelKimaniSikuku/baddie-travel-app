import React from 'react';
import { act, create } from 'react-test-renderer';
import { beforeEach, afterEach, expect, it, vi } from 'vitest';
import { useDiscovery } from './useSupabase';
import { profilesService } from '../services/profiles';
import { matchingService } from '../services/matching';
vi.mock('../lib/supabase', () => ({isDemo:false,supabase:{}}));
vi.mock('../services/profiles', () => ({profilesService:{discoverTravelers:vi.fn()}}));
vi.mock('../services/matching', () => ({matchingService:{swipe:vi.fn()}}));
let hook, view;
function Harness(){hook=useDiscovery('self');return null;}
beforeEach(()=>{vi.clearAllMocks();profilesService.discoverTravelers.mockResolvedValue({data:[{id:'a'},{id:'b'}]});});
afterEach(()=>{if(view)act(()=>view.unmount());});
it('shows load errors and supports retry',async()=>{
 profilesService.discoverTravelers.mockRejectedValueOnce(new Error('offline'));
 await act(async()=>{view=create(<Harness/>);});
 expect(hook.loading).toBe(false);expect(hook.error).toMatch(/couldn’t load/);
 await act(async()=>{await hook.refresh();});
 expect(hook.error).toBeNull();expect(hook.currentTraveler.id).toBe('a');
});
it('keeps the card on rejected writes and prevents duplicate swipes',async()=>{
 await act(async()=>{view=create(<Harness/>);});
 let reject; matchingService.swipe.mockReturnValueOnce(new Promise((_,no)=>{reject=no;}));
 let first;
 act(()=>{first=hook.swipe('a','like');hook.swipe('a','like');});
 expect(matchingService.swipe).toHaveBeenCalledTimes(1);
 await act(async()=>{reject(new Error('offline'));await first;});
 expect(hook.currentTraveler.id).toBe('a');expect(hook.saving).toBe(false);
 matchingService.swipe.mockResolvedValueOnce({error:null,isMatch:false});
 await act(async()=>{await hook.swipe('a','like');});
 expect(hook.currentTraveler.id).toBe('b');
});
